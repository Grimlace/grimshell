//! grimshell — the helper binary of the grimshell desktop shell.
//!
//! `grimshell` (no args / `daemon`) runs the user's Lua config (`settings.lua` + `init.lua`) and talks to the
//! Quickshell side over JSON lines: config/widgets/errors/logs on stdout,
//! commands on stdin. Exits when stdin closes (i.e. when the shell goes away).
//!
//! stdin commands:
//!   {"type":"reload"}                         re-run the config
//!   {"type":"render","id":"w"}                re-render a Lua widget
//!   {"type":"input","id":"w","button":"left"} click/scroll on a Lua widget
//!   {"type":"event","name":"n","data":{...}}  run qs.on(n) hooks
//! stdout messages:
//!   {"type":"config","fallback":bool,"data":{config,locked,widgets,events}}
//!   {"type":"widget","id":"w","data":{text,icon,color,tooltip,visible}}
//!   {"type":"error","stage":"settings|init|internal","message":"..."}
//!   {"type":"log","level":"info|warn|error","message":"..."}

mod calendar;
mod images;
mod json;
mod matugen;
mod runtime;
mod search;
mod settings;
mod state;
mod themes;

use anyhow::{Context, Result, bail};
use notify::Watcher;
use runtime::Runtime;
use serde_json::json;
use std::io::{BufRead, Write};
use std::path::PathBuf;
use std::sync::mpsc::{self, RecvTimeoutError};
use std::time::{Duration, Instant};

const EXAMPLE_SETTINGS: &str = include_str!("../../examples/settings.lua");
const EXAMPLE_INIT: &str = include_str!("../../examples/init.lua");

pub struct Paths {
    pub config: PathBuf,
    pub data: PathBuf,
    pub state: PathBuf,
    pub cache: PathBuf,
}

impl Paths {
    fn from_env() -> Self {
        let home = std::env::var_os("HOME")
            .map(PathBuf::from)
            .unwrap_or_default();
        let xdg = |var: &str, fallback: &str| {
            std::env::var_os(var)
                .map(PathBuf::from)
                .filter(|p| p.is_absolute())
                .unwrap_or_else(|| home.join(fallback))
        };
        let config = std::env::var_os("GRIMSHELL_CONFIG_DIR")
            .map(PathBuf::from)
            .unwrap_or_else(|| xdg("XDG_CONFIG_HOME", ".config").join("grimshell"));
        let data = std::env::var_os("GRIMSHELL_DATA_DIR")
            .map(PathBuf::from)
            .unwrap_or_else(|| xdg("XDG_DATA_HOME", ".local/share").join("grimshell"));
        let state = std::env::var_os("GRIMSHELL_STATE_DIR")
            .map(PathBuf::from)
            .unwrap_or_else(|| xdg("XDG_STATE_HOME", ".local/state").join("grimshell"));
        let cache = std::env::var_os("GRIMSHELL_CACHE_DIR")
            .map(PathBuf::from)
            .unwrap_or_else(|| xdg("XDG_CACHE_HOME", ".cache").join("grimshell"));
        Self {
            config,
            data,
            state,
            cache,
        }
    }
    pub fn settings(&self) -> PathBuf {
        self.config.join("settings.lua")
    }
    pub fn init(&self) -> PathBuf {
        self.config.join("init.lua")
    }
    pub fn state_file(&self) -> PathBuf {
        self.state.join("state.json")
    }
}

pub fn emit(msg: serde_json::Value) {
    let mut out = std::io::stdout().lock();
    let _ = writeln!(out, "{msg}");
    let _ = out.flush();
}

pub fn log(level: &str, message: impl Into<String>) {
    emit(json!({ "type": "log", "level": level, "message": message.into() }));
}

/// Load the user config; on failure report it, and fall back to defaults if we
/// have nothing better (first start), otherwise keep the previous runtime.
fn reload(paths: &Paths, current: &mut Option<Runtime>) {
    let loaded = match Runtime::load(paths, true) {
        Ok(rt) => Some((rt, false)),
        Err((stage, message)) => {
            emit(json!({ "type": "error", "stage": stage.name(), "message": message }));
            if current.is_some() {
                None
            } else {
                match Runtime::load(paths, false) {
                    Ok(rt) => Some((rt, true)),
                    Err((_, m)) => {
                        log("error", format!("defaults failed to load: {m}"));
                        None
                    }
                }
            }
        }
    };
    if let Some((mut rt, fallback)) = loaded {
        let st = state::load(paths);
        for w in themes::attach(paths, &mut rt.output, &st) {
            emit(json!({ "type": "error", "stage": "theme", "message": w }));
        }
        rt.output["state"] = st;
        emit(json!({ "type": "config", "fallback": fallback, "data": rt.output }));
        if !fallback {
            snapshot(paths, &rt.output);
        }
        rt.render_all();
        *current = Some(rt);
    }
}

enum Event {
    FsChange,
    Stdin(String),
    StdinClosed,
}

fn daemon(paths: Paths) -> Result<()> {
    let (tx, rx) = mpsc::channel::<Event>();

    let stx = tx.clone();
    std::thread::spawn(move || {
        for line in std::io::stdin().lock().lines() {
            match line {
                Ok(l) if !l.trim().is_empty() => {
                    let _ = stx.send(Event::Stdin(l));
                }
                Ok(_) => {}
                Err(_) => break,
            }
        }
        let _ = stx.send(Event::StdinClosed);
    });

    let wtx = tx.clone();
    let mut watcher = notify::recommended_watcher(move |res: notify::Result<notify::Event>| {
        if let Ok(ev) = res {
            // *.lua anywhere, or theme files in themes/
            let relevant = ev.paths.iter().any(|p| {
                p.extension().is_some_and(|e| e == "lua")
                    || (p.extension().is_some_and(|e| e == "json")
                        && p.parent()
                            .and_then(|d| d.file_name())
                            .is_some_and(|d| d == "themes"))
            });
            if relevant && !ev.kind.is_access() {
                let _ = wtx.send(Event::FsChange);
            }
        }
    })?;
    // Make the folder so it can be watched from the start: the settings GUI
    // creates settings.lua in it later, and that has to reload live. An empty
    // folder still means "all defaults".
    if !paths.config.is_dir() {
        if let Err(e) = std::fs::create_dir_all(&paths.config) {
            log("warn", format!("creating {}: {e}", paths.config.display()));
        }
    }
    if paths.config.is_dir() {
        watcher.watch(&paths.config, notify::RecursiveMode::Recursive)?;
    }

    let mut runtime: Option<Runtime> = None;
    reload(&paths, &mut runtime);

    loop {
        let timeout = runtime
            .as_ref()
            .and_then(Runtime::next_due)
            .map(|due| due.saturating_duration_since(Instant::now()))
            .unwrap_or(Duration::from_secs(3600));
        match rx.recv_timeout(timeout) {
            Ok(Event::FsChange) => {
                // debounce editor write bursts
                while rx
                    .recv_timeout(Duration::from_millis(120))
                    .is_ok_and(|e| matches!(e, Event::FsChange))
                {}
                reload(&paths, &mut runtime);
            }
            Ok(Event::Stdin(line)) => handle_command(&line, &paths, &mut runtime),
            Ok(Event::StdinClosed) | Err(RecvTimeoutError::Disconnected) => break,
            Err(RecvTimeoutError::Timeout) => {}
        }
        if let Some(rt) = runtime.as_mut() {
            rt.tick();
        }
    }
    Ok(())
}

fn handle_command(line: &str, paths: &Paths, runtime: &mut Option<Runtime>) {
    let Ok(msg) = serde_json::from_str::<serde_json::Value>(line) else {
        log("warn", format!("bad command: {line}"));
        return;
    };
    let id = msg["id"].as_str().unwrap_or_default();
    match (msg["type"].as_str(), runtime.as_ref()) {
        (Some("reload"), _) => reload(paths, runtime),
        (Some("ping"), _) => emit(json!({ "type": "pong" })),
        // runtime state (e.g. light/dark toggle): {"type":"set_state","key":"k","value":v}
        (Some("set_state"), _) => match msg["key"].as_str() {
            Some(key) => match state::set(paths, key, msg["value"].clone()) {
                Ok(s) => {
                    emit(json!({ "type": "state", "data": s }));
                    if let Some(rt) = runtime.as_mut() {
                        rt.output["state"] = s.clone();
                        snapshot(paths, &rt.output);
                    }
                    // a new wallpaper re-themes when matugen follows it
                    if key == "wallpaper" {
                        if let Some(rt) = runtime.as_mut() {
                            let theme = &rt.output["config"]["theme"];
                            if theme["source"] == "matugen" && theme["matugen"]["image"].is_null() && theme["matugen"]["color"].is_null() {
                                for w in themes::attach(paths, &mut rt.output, &s) {
                                    emit(json!({ "type": "error", "stage": "theme", "message": w }));
                                }
                                rt.output["state"] = s.clone();
                                emit(json!({ "type": "config", "fallback": false, "data": rt.output }));
                            }
                        }
                    }
                    if let Some(rt) = runtime.as_ref() {
                        rt.dispatch("state", &json!({ "key": key, "value": msg["value"] }));
                    }
                }
                Err(e) => log("error", format!("writing state: {e}")),
            },
            None => log("warn", "set_state without key"),
        },
        // settings GUI: {"type":"settings_read"} → {"type":"settings",defaults,user,themes,file}
        (Some("settings_read"), _) => emit_settings(paths),
        // {"type":"settings_set","path":["bar","height"],"value":30}; value null = back to default
        (Some("settings_set"), _) => {
            let keys: Vec<String> = msg["path"].as_array().map(|a| a.iter().filter_map(|k| k.as_str().map(String::from)).collect()).unwrap_or_default();
            let value = if msg["value"].is_null() { None } else { Some(&msg["value"]) };
            match settings::set(&paths.settings(), &keys, value) {
                Ok(()) => emit_settings(paths),
                Err(e) => emit(json!({ "type": "error", "stage": "settings_gui", "message": format!("{e:#}") })),
            }
        }
        // spotlight: {"type":"search","id":n,"query":"…","categories":["files","content"],"limit":50}
        // → {"type":"search","id":n,"files":[…],"content":[…],"indexing":bool}
        (Some("search"), rt) => {
            let roots = rt
                .map(|rt| search::roots_from(&rt.output["config"]))
                .unwrap_or_else(|| vec![search::expand("~")]);
            search::request(roots, search::parse_request(&msg));
        }
        // calendar / world clocks (see calendar.rs)
        (Some("calendar"), rt) => {
            let dir = calendar_dir(paths, rt);
            watch_calendar(&dir);
            let day = |k: &str| chrono::NaiveDate::parse_from_str(msg[k].as_str().unwrap_or(""), "%Y-%m-%d").ok();
            match (day("from"), day("to")) {
                (Some(from), Some(to)) => emit(json!({ "type": "calendar", "id": msg["id"], "events": calendar::query(&dir, from, to) })),
                _ => log("warn", "calendar: from/to must be YYYY-MM-DD"),
            }
        }
        (Some("calendar_save"), rt) => {
            let dir = calendar_dir(paths, rt);
            if let Err(e) = calendar::save(&dir, &msg) {
                emit(json!({ "type": "error", "stage": "calendar", "message": e }));
            }
            watch_calendar(&dir);
        }
        (Some("calendar_delete"), rt) => {
            let dir = calendar_dir(paths, rt);
            if let Err(e) = calendar::delete(&dir, msg["uid"].as_str().unwrap_or("")) {
                emit(json!({ "type": "error", "stage": "calendar", "message": e }));
            }
        }
        (Some("zones"), _) => {
            let names: Vec<String> = msg["zones"].as_array().map(|a| a.iter().filter_map(|z| z.as_str().map(String::from)).collect()).unwrap_or_default();
            emit(json!({ "type": "zones", "id": msg["id"], "zones": calendar::zones(&names) }));
        }
        // scaled wallpaper / thumbnail copies (see images.rs)
        (Some("image"), _) => images::request(&paths.cache, &msg),
        (Some("render"), Some(rt)) => rt.render(id),
        (Some("input"), Some(rt)) => rt.input(id, msg["button"].as_str().unwrap_or("left")),
        (Some("event"), Some(rt)) => {
            rt.dispatch(msg["name"].as_str().unwrap_or_default(), &msg["data"])
        }
        (_, None) => {}
        (other, _) => log("warn", format!("unknown command: {other:?}")),
    }
}

fn init(paths: &Paths) -> Result<()> {
    std::fs::create_dir_all(&paths.config)
        .with_context(|| format!("creating {}", paths.config.display()))?;
    for (path, content) in [
        (paths.settings(), EXAMPLE_SETTINGS),
        (paths.init(), EXAMPLE_INIT),
    ] {
        if path.exists() {
            println!("exists, skipped: {}", path.display());
        } else {
            std::fs::write(&path, content)?;
            println!("created: {}", path.display());
        }
    }
    Ok(())
}

fn dump(paths: &Paths) -> Result<()> {
    match Runtime::load(paths, true) {
        Ok(mut rt) => {
            let st = state::load(paths);
            for w in themes::attach(paths, &mut rt.output, &st) {
                eprintln!("theme warning: {w}");
            }
            rt.output["state"] = st;
            println!("{}", serde_json::to_string_pretty(&rt.output)?);
            Ok(())
        }
        Err((stage, msg)) => bail!("{} error: {msg}", stage.name()),
    }
}

/// `grimshell ipc <target> <fn> [args…]` → `qs … ipc call …`; bare `grimshell ipc`
/// lists targets. The shell is found via $GRIMSHELL_SHELL (a path, used by the
/// dev session) or as the Quickshell config named "grimshell"
/// (~/.config/quickshell/grimshell).
/// `qs` aimed at this shell: $GRIMSHELL_SHELL (a checkout or the installed
/// copy) or the Quickshell config named "grimshell".
fn qs() -> std::process::Command {
    let mut cmd = std::process::Command::new("qs");
    match std::env::var_os("GRIMSHELL_SHELL").filter(|p| !p.is_empty()) {
        Some(path) => cmd.arg("-p").arg(path),
        None => cmd.args(["-c", "grimshell"]),
    };
    cmd
}

fn ipc(args: Vec<String>) -> Result<()> {
    use std::os::unix::process::CommandExt;
    let mut cmd = qs();
    cmd.arg("ipc");
    match args.first().map(String::as_str) {
        None | Some("show") => cmd.arg("show"),
        Some("-h" | "--help") => {
            println!("usage: grimshell ipc [<target> <function> [args…]]\n\nTargets and functions are listed by `grimshell ipc`.");
            return Ok(());
        }
        Some(_) => cmd.arg("call").args(&args),
    };
    Err(cmd.exec()).context("running qs (is quickshell installed?)")
}

/// Start the shell (for niri: spawn-at-startup "grimshell" "run").
fn run() -> Result<()> {
    use std::os::unix::process::CommandExt;
    Err(qs().exec()).context("running qs (is quickshell installed?)")
}

/// Open the settings window (the "Grimshell Settings" app), optionally on a page.
fn open_settings(page: Option<String>) -> Result<()> {
    let ok = qs()
        .args(["ipc", "call", "settings", "open", &page.unwrap_or_default()])
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::null())
        .status()
        .is_ok_and(|s| s.success());
    if !ok {
        let msg = "grimshell isn't running. Start it with `grimshell run` (e.g. spawn-at-startup in niri).";
        let _ = std::process::Command::new("notify-send")
            .args(["-a", "grimshell", "Grimshell Settings", msg])
            .status();
        bail!("{msg}");
    }
    Ok(())
}

fn main() -> Result<()> {
    let paths = Paths::from_env();
    match std::env::args().nth(1).as_deref() {
        None | Some("daemon") => daemon(paths),
        Some("dump") => dump(&paths),
        Some("init") => init(&paths),
        Some("themes") => {
            for t in themes::list(&paths) {
                println!("{t}");
            }
            Ok(())
        }
        Some("paths") => {
            println!(
                "config: {}\ndata:   {}\nstate:  {}",
                paths.config.display(),
                paths.data.display(),
                paths.state.display()
            );
            Ok(())
        }
        Some("ipc") => ipc(std::env::args().skip(2).collect()),
        Some("run") => run(),
        Some("settings") => open_settings(std::env::args().nth(2)),
        Some("search") => search::cli(&std::env::args().skip(2).collect::<Vec<_>>()),
        Some(_) => bail!(
            "usage: grimshell [run|settings [page]|daemon|dump|init|paths|themes|ipc <target> <function> [args…]]"
        ),
    }
}

/// calendar.dir from the config, else $XDG_DATA_HOME/grimshell/calendar
fn calendar_dir(paths: &Paths, rt: Option<&Runtime>) -> PathBuf {
    rt.and_then(|rt| rt.output["config"]["calendar"]["dir"].as_str().map(String::from))
        .map(|d| matugen::expand(&d))
        .unwrap_or_else(|| paths.data.join("calendar"))
}

/// Tell the shell when calendar files change (edited elsewhere, synced, ours).
fn watch_calendar(dir: &std::path::Path) {
    use std::sync::Mutex;
    static WATCH: Mutex<Option<(PathBuf, notify::RecommendedWatcher)>> = Mutex::new(None);
    let mut w = WATCH.lock().unwrap();
    if w.as_ref().is_some_and(|(d, _)| d == dir) {
        return;
    }
    let _ = std::fs::create_dir_all(dir);
    let last = Mutex::new(Instant::now() - Duration::from_secs(1));
    let watcher = notify::recommended_watcher(move |res: notify::Result<notify::Event>| {
        let Ok(ev) = res else { return };
        if ev.kind.is_access() || !ev.paths.iter().any(|p| p.extension().is_some_and(|e| e.eq_ignore_ascii_case("ics"))) {
            return;
        }
        let mut l = last.lock().unwrap();
        if l.elapsed() > Duration::from_millis(150) {
            *l = Instant::now();
            // let a burst of writes settle before the shell re-reads
            std::thread::spawn(|| {
                std::thread::sleep(Duration::from_millis(150));
                emit(json!({ "type": "calendar_changed" }));
            });
        }
    });
    match watcher {
        Ok(mut wt) => {
            if wt.watch(dir, notify::RecursiveMode::NonRecursive).is_ok() {
                *w = Some((dir.to_path_buf(), wt));
            }
        }
        Err(e) => log("warn", format!("watching {}: {e}", dir.display())),
    }
}

/// The last good config (with themes and state) for the shell's first frame:
/// it reads this synchronously at startup instead of drawing with fallbacks
/// until the daemon answers. $XDG_CACHE_HOME/grimshell/last-config.json
fn snapshot(paths: &Paths, output: &serde_json::Value) {
    let path = paths.cache.join("last-config.json");
    let tmp = path.with_extension("json.tmp");
    let res = std::fs::create_dir_all(&paths.cache)
        .and_then(|_| std::fs::write(&tmp, output.to_string()))
        .and_then(|_| std::fs::rename(&tmp, &path));
    if let Err(e) = res {
        log("warn", format!("writing {}: {e}", path.display()));
    }
}

fn emit_settings(paths: &Paths) {
    match runtime::settings_tables(paths) {
        Ok(mut s) => {
            s["type"] = json!("settings");
            s["themes"] = json!(themes::list(paths));
            emit(s);
        }
        Err(e) => emit(json!({ "type": "error", "stage": "settings_gui", "message": e })),
    }
}
