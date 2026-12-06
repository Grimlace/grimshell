//! The Lua runtime: loads defaults + settings.lua + init.lua and services
//! widget renders, clicks and event hooks afterwards.

use crate::json as conv;
use crate::{Paths, emit, log};
use mlua::{Function, Lua, Table, Value};
use serde_json::json;
use std::cell::RefCell;
use std::collections::HashMap;
use std::process::{Command, Stdio};
use std::rc::Rc;
use std::time::{Duration, Instant};

const DEFAULTS: &str = include_str!("../lua/defaults.lua");
const PRELUDE: &str = include_str!("../lua/prelude.lua");
const MIN_INTERVAL: Duration = Duration::from_millis(100);

#[derive(Debug)]
pub enum Stage {
    Settings,
    Init,
    Internal,
}

impl Stage {
    pub fn name(&self) -> &'static str {
        match self {
            Stage::Settings => "settings",
            Stage::Init => "init",
            Stage::Internal => "internal",
        }
    }
}

pub struct Runtime {
    // Kept alive: the driver's functions and the user's closures live in it.
    _lua: Lua,
    driver: Table,
    list_mt: Table,
    pub output: serde_json::Value,
    /// Widget ids Lua asked to re-render via qs.refresh().
    refresh: Rc<RefCell<Vec<String>>>,
    /// id -> (interval, next due)
    schedule: HashMap<String, (Duration, Instant)>,
}

impl Runtime {
    pub fn load(paths: &Paths, user: bool) -> Result<Runtime, (Stage, String)> {
        let internal = |e: mlua::Error| (Stage::Internal, e.to_string());
        let lua = Lua::new();

        // `require` resolves modules from the config dir so configs can be split up.
        let package: Table = lua.globals().get("package").map_err(internal)?;
        let dir = paths.config.display();
        package
            .set("path", format!("{dir}/?.lua;{dir}/?/init.lua"))
            .map_err(internal)?;

        let refresh = Rc::new(RefCell::new(Vec::new()));
        let native = native_table(&lua, paths, refresh.clone()).map_err(internal)?;
        let defaults: Value = lua
            .load(DEFAULTS)
            .set_name("@defaults.lua")
            .eval()
            .map_err(internal)?;
        let driver: Table = lua
            .load(PRELUDE)
            .set_name("@prelude.lua")
            .call((native, defaults))
            .map_err(internal)?;

        let settings: Value = if user && paths.settings().exists() {
            lua.load(paths.settings())
                .eval()
                .map_err(|e| (Stage::Settings, e.to_string()))?
        } else {
            Value::Nil
        };
        driver
            .get::<Function>("load_settings")
            .and_then(|f| f.call::<()>(settings))
            .map_err(|e| (Stage::Settings, e.to_string()))?;

        if user && paths.init().exists() {
            lua.load(paths.init())
                .exec()
                .map_err(|e| (Stage::Init, e.to_string()))?;
        }

        let result: Value = driver
            .get::<Function>("finish")
            .and_then(|f| f.call(()))
            .map_err(internal)?;
        let list_mt: Table = driver.get("List").map_err(internal)?;
        let output = conv::to_json(&result, &list_mt).map_err(internal)?;

        let now = Instant::now();
        let schedule = output["widgets"]
            .as_object()
            .map(|w| {
                w.iter()
                    .filter_map(|(id, meta)| {
                        let ms = meta["interval"].as_u64()?;
                        let iv = Duration::from_millis(ms).max(MIN_INTERVAL);
                        Some((id.clone(), (iv, now + iv))) // first render happens in render_all
                    })
                    .collect()
            })
            .unwrap_or_default();

        Ok(Runtime {
            _lua: lua,
            driver,
            list_mt,
            output,
            refresh,
            schedule,
        })
    }

    fn call(&self, name: &str, args: impl mlua::IntoLuaMulti) -> mlua::Result<Value> {
        self.driver.get::<Function>(name)?.call(args)
    }

    pub fn render(&self, id: &str) {
        match self
            .call("render", id)
            .and_then(|v| conv::to_json(&v, &self.list_mt))
        {
            Ok(serde_json::Value::Null) => {}
            Ok(data) => emit(json!({ "type": "widget", "id": id, "data": data })),
            Err(e) => log("error", format!("widget `{id}` render failed:\n{e}")),
        }
    }

    pub fn render_all(&mut self) {
        let ids: Vec<String> = self.output["widgets"]
            .as_object()
            .map(|w| w.keys().cloned().collect())
            .unwrap_or_default();
        for id in ids {
            self.render(&id);
        }
    }

    /// Mouse input on a Lua widget: button is "left" | "middle" | "right" | "scroll_up" | "scroll_down".
    pub fn input(&self, id: &str, button: &str) {
        match self.call("input", (id, button)) {
            Ok(Value::Boolean(false)) => {}
            Ok(_) => self.render(id),
            Err(e) => log("error", format!("widget `{id}` input handler failed:\n{e}")),
        }
    }

    /// Run qs.on(name, ...) handlers with a JSON payload.
    pub fn dispatch(&self, name: &str, payload: &serde_json::Value) {
        let result = (|| -> mlua::Result<()> {
            let lua = self.driver.get::<Function>("dispatch")?;
            let value = conv::from_json(&self._lua, payload)?;
            lua.call::<()>((name, value))
        })();
        if let Err(e) = result {
            log("error", format!("event `{name}` handler failed:\n{e}"));
        }
    }

    /// Next time a scheduled widget is due (for the main loop's timeout).
    pub fn next_due(&self) -> Option<Instant> {
        self.schedule.values().map(|(_, due)| *due).min()
    }

    /// Render widgets that are due, plus any qs.refresh() requests.
    pub fn tick(&mut self) {
        let now = Instant::now();
        let due: Vec<String> = self
            .schedule
            .iter_mut()
            .filter(|(_, (_, next))| *next <= now)
            .map(|(id, (iv, next))| {
                *next = now + *iv;
                id.clone()
            })
            .collect();
        for id in due {
            self.render(&id);
        }
        let pending: Vec<String> = self.refresh.borrow_mut().drain(..).collect();
        for id in pending {
            self.render(&id);
        }
    }
}

fn native_table(
    lua: &Lua,
    paths: &Paths,
    refresh: Rc<RefCell<Vec<String>>>,
) -> mlua::Result<Table> {
    let t = lua.create_table()?;

    t.set(
        "exec",
        lua.create_function(|_, cmd: String| {
            let out = Command::new("sh")
                .arg("-c")
                .arg(&cmd)
                .stdin(Stdio::null())
                .stderr(Stdio::inherit())
                .output()
                .map_err(mlua::Error::external)?;
            let stdout = String::from_utf8_lossy(&out.stdout).trim_end().to_string();
            Ok((stdout, out.status.code().unwrap_or(-1)))
        })?,
    )?;

    t.set(
        "spawn",
        lua.create_function(|_, cmd: Value| {
            let mut command = match cmd {
                Value::String(s) => {
                    let mut c = Command::new("sh");
                    c.arg("-c").arg(s.to_str()?.to_string());
                    c
                }
                Value::Table(t) => {
                    let argv: Vec<String> = t.sequence_values().collect::<mlua::Result<_>>()?;
                    let Some((prog, args)) = argv.split_first() else {
                        return Err(mlua::Error::runtime("qs.spawn: empty argv"));
                    };
                    let mut c = Command::new(prog);
                    c.args(args);
                    c
                }
                _ => {
                    return Err(mlua::Error::runtime(
                        "qs.spawn: expected string or argv table",
                    ));
                }
            };
            let mut child = command
                .stdin(Stdio::null())
                .stdout(Stdio::null())
                .spawn()
                .map_err(mlua::Error::external)?;
            std::thread::spawn(move || child.wait()); // reap
            Ok(())
        })?,
    )?;

    t.set(
        "log",
        lua.create_function(|_, msg: String| {
            log("info", msg);
            Ok(())
        })?,
    )?;

    t.set(
        "refresh",
        lua.create_function(move |_, id: String| {
            refresh.borrow_mut().push(id);
            Ok(())
        })?,
    )?;

    let p = lua.create_table()?;
    p.set("config", paths.config.display().to_string())?;
    p.set("data", paths.data.display().to_string())?;
    t.set("paths", p)?;
    Ok(t)
}

/// For the settings GUI: the built-in defaults and what settings.lua itself
/// sets (not init.lua), both as JSON.
pub fn settings_tables(paths: &Paths) -> Result<serde_json::Value, String> {
    let lua = Lua::new();
    let list_mt = lua.create_table().map_err(|e| e.to_string())?;
    let defaults: Value = lua
        .load(DEFAULTS)
        .set_name("@defaults.lua")
        .eval()
        .map_err(|e| e.to_string())?;
    let user: Value = if paths.settings().exists() {
        lua.load(paths.settings()).eval().map_err(|e| e.to_string())?
    } else {
        Value::Nil
    };
    Ok(serde_json::json!({
        "defaults": conv::to_json(&defaults, &list_mt).map_err(|e| e.to_string())?,
        "user": conv::to_json(&user, &list_mt).map_err(|e| e.to_string())?,
        "file": paths.settings().display().to_string(),
        "init": paths.init().display().to_string(),
    }))
}
