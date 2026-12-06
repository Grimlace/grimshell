//! Material You schemes from matugen (`theme.source = "matugen"`).
//!
//! Runs `matugen` with a private config (the user's own matugen config and
//! templates are never touched: `--dry-run`) and turns its JSON into our two
//! theme objects (dark + light). Results are cached by input, since an image
//! can take a second or more.
//!
//! Lua:
//!   theme.matugen = {
//!     image = nil,          -- image path; nil = the current wallpaper (state.wallpaper)
//!     color = nil,          -- or a seed colour "#7aa2f7" (wins over image)
//!     scheme = "tonal-spot",-- content | expressive | fidelity | fruit-salad | monochrome |
//!                           -- neutral | rainbow | tonal-spot | vibrant
//!     contrast = 0,         -- -1 … 1
//!     pick = "saturation",  -- image colour choice: darkness | lightness | saturation |
//!                           -- less-saturation | value, or 0-4 (0 = most dominant)
//!     semantic = { warning = "#f9a825", success = "#43a047", info = "#29b6f6" },
//!   }                       -- semantic colours are blended toward the scheme

use crate::Paths;
use serde_json::{Map, Value, json};
use std::hash::{DefaultHasher, Hash, Hasher};
use std::path::PathBuf;
use std::process::Command;

pub const SCHEMES: &[&str] = &[
    "content",
    "expressive",
    "fidelity",
    "fruit-salad",
    "monochrome",
    "neutral",
    "rainbow",
    "tonal-spot",
    "vibrant",
];
const PICKS: &[&str] = &["darkness", "lightness", "saturation", "less-saturation", "value"];

pub fn expand(p: &str) -> PathBuf {
    match p.strip_prefix("~/") {
        Some(rest) => std::env::var_os("HOME").map(PathBuf::from).unwrap_or_default().join(rest),
        None => PathBuf::from(p),
    }
}

fn is_hex(s: &str) -> bool {
    let h = s.trim_start_matches('#');
    s.starts_with('#') && matches!(h.len(), 3 | 6) && h.chars().all(|c| c.is_ascii_hexdigit())
}

/// `(dark, light)` themes, or an error message.
pub fn generate(paths: &Paths, cfg: &Value, state: &Value) -> Result<(Value, Value), String> {
    let scheme = cfg["scheme"].as_str().unwrap_or("tonal-spot");
    if !SCHEMES.contains(&scheme) {
        return Err(format!(
            "theme.matugen.scheme `{scheme}` is not one of: {}",
            SCHEMES.join(", ")
        ));
    }
    let contrast = cfg["contrast"].as_f64().unwrap_or(0.0).clamp(-1.0, 1.0);

    // source: colour, image, or the wallpaper
    let mut args: Vec<String> = Vec::new();
    let mut key = format!("{scheme}|{contrast}");
    if let Some(c) = cfg["color"].as_str() {
        if !is_hex(c) {
            return Err(format!("theme.matugen.color `{c}` is not a #hex colour"));
        }
        args.extend(["color".into(), "hex".into(), c.into()]);
        key += &format!("|color:{c}");
    } else {
        let src = cfg["image"]
            .as_str()
            .or_else(|| state["wallpaper"].as_str())
            .ok_or("theme.matugen has no image/color and no wallpaper is set")?;
        let path = expand(src);
        let meta = std::fs::metadata(&path).map_err(|e| format!("{}: {e}", path.display()))?;
        let mtime = meta
            .modified()
            .ok()
            .and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok())
            .map(|d| d.as_secs())
            .unwrap_or(0);
        args.extend(["image".into(), path.display().to_string()]);
        match &cfg["pick"] {
            Value::Number(n) => {
                let i = n.as_u64().unwrap_or(0).min(4);
                args.extend(["--source-color-index".into(), i.to_string()]);
            }
            v => {
                let p = v.as_str().unwrap_or("saturation");
                if !PICKS.contains(&p) {
                    return Err(format!(
                        "theme.matugen.pick `{p}` is not 0-4 or one of: {}",
                        PICKS.join(", ")
                    ));
                }
                args.extend(["--prefer".into(), p.into()]);
            }
        }
        key += &format!("|image:{}|{}|{mtime}|{}", path.display(), meta.len(), cfg["pick"]);
    }

    // semantic colours, harmonized by matugen (custom_colors)
    let mut semantic = Map::new();
    for (name, default) in [("warning", "#f9a825"), ("success", "#43a047"), ("info", "#29b6f6")] {
        let c = cfg["semantic"][name].as_str().unwrap_or(default);
        if is_hex(c) {
            semantic.insert(name.into(), json!(c));
        }
    }
    key += &format!("|{}", Value::Object(semantic.clone()));
    key += &format!("|v1|{}", version());

    let mut h = DefaultHasher::new();
    key.hash(&mut h);
    let cache_dir = paths.cache.join("matugen");
    let cache = cache_dir.join(format!("{:016x}.json", h.finish()));
    let raw: Value = match std::fs::read_to_string(&cache)
        .ok()
        .and_then(|t| serde_json::from_str(&t).ok())
    {
        Some(v) => v,
        None => {
            let v = run(&cache_dir, &args, scheme, contrast, &semantic)?;
            let _ = std::fs::write(&cache, v.to_string());
            v
        }
    };
    let name = format!("matugen {scheme}");
    Ok((convert(&raw, "dark", &name), convert(&raw, "light", &name)))
}

fn version() -> String {
    // once per daemon: reloads shouldn't spawn a process each time
    static V: std::sync::OnceLock<String> = std::sync::OnceLock::new();
    V.get_or_init(|| {
        Command::new("matugen")
            .arg("--version")
            .output()
            .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
            .unwrap_or_default()
    })
    .clone()
}

fn run(
    dir: &std::path::Path,
    source: &[String],
    scheme: &str,
    contrast: f64,
    semantic: &Map<String, Value>,
) -> Result<Value, String> {
    std::fs::create_dir_all(dir).map_err(|e| format!("{}: {e}", dir.display()))?;
    // private config: only our custom colours, no templates
    let mut toml = String::from("[config]\n[config.custom_colors]\n");
    for (k, v) in semantic {
        toml += &format!("{k} = \"{}\"\n", v.as_str().unwrap_or_default());
    }
    toml += "[templates]\n";
    let conf = dir.join("config.toml");
    std::fs::write(&conf, toml).map_err(|e| format!("{}: {e}", conf.display()))?;

    let out = Command::new("matugen")
        .arg("-c")
        .arg(&conf)
        .args(source)
        .args(["-t", &format!("scheme-{scheme}"), "-m", "dark"])
        .arg(format!("--contrast={contrast}"))
        .args(["--dry-run", "--json", "hex", "-q"])
        .output()
        .map_err(|e| format!("running matugen (is it installed?): {e}"))?;
    if !out.status.success() {
        let err = String::from_utf8_lossy(&out.stderr);
        // matugen's report is colourful and multi-line; keep the useful lines
        let msg: Vec<&str> = err
            .lines()
            .map(str::trim)
            .filter(|l| l.chars().next().is_some_and(|c| c.is_ascii_digit()))
            .collect();
        return Err(format!("matugen failed: {}", strip_ansi(&msg.join(" "))));
    }
    serde_json::from_slice(&out.stdout).map_err(|e| format!("matugen output: {e}"))
}

fn strip_ansi(s: &str) -> String {
    let mut out = String::new();
    let mut esc = false;
    for c in s.chars() {
        match (esc, c) {
            (false, '\x1b') => esc = true,
            (true, 'm') => esc = false,
            (true, _) => {}
            _ => out.push(c),
        }
    }
    out
}

/// matugen `{colors: {role: {dark: {color}, light: {color}}}}` → our theme object
fn convert(raw: &Value, mode: &str, name: &str) -> Value {
    let mut colors = Map::new();
    if let Some(roles) = raw["colors"].as_object() {
        for (role, v) in roles {
            if let Some(c) = v[mode]["color"].as_str() {
                colors.insert(role.clone(), json!(c));
            }
        }
    }
    json!({ "name": name, "mode": mode, "colors": colors, "palette": {}, "id": format!("matugen-{mode}") })
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn hex() {
        assert!(is_hex("#abc") && is_hex("#a1b2c3"));
        assert!(!is_hex("abc") && !is_hex("#abcd") && !is_hex("#ggg"));
    }
    #[test]
    fn converts() {
        let raw = json!({"colors":{"primary":{"dark":{"color":"#fff"},"light":{"color":"#000"}}}});
        assert_eq!(convert(&raw, "light", "x")["colors"]["primary"], "#000");
    }
}
