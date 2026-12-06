//! Colour themes: JSON files with Material 3 role names (the same roles
//! matugen produces), plus a few extras (warning/success/info, muted text).
//!
//! Lookup for a name: `<config>/themes/<name>.json`, then the built-in set.
//! The resolved dark + light themes are attached to the config output as
//! `themes = { dark = {...}, light = {...} }`. With `theme.source = "matugen"`
//! they are generated instead (see matugen.rs).

use crate::Paths;
use serde_json::{Value, json};

const BUILTIN: &[(&str, &str)] = &[
    (
        "catppuccin-latte",
        include_str!("../themes/catppuccin-latte.json"),
    ),
    (
        "catppuccin-frappe",
        include_str!("../themes/catppuccin-frappe.json"),
    ),
    (
        "catppuccin-macchiato",
        include_str!("../themes/catppuccin-macchiato.json"),
    ),
    (
        "catppuccin-mocha",
        include_str!("../themes/catppuccin-mocha.json"),
    ),
];
const DEFAULT_DARK: &str = "catppuccin-mocha";
const DEFAULT_LIGHT: &str = "catppuccin-latte";

fn load(paths: &Paths, name: &str) -> Result<Value, String> {
    let user = paths.config.join("themes").join(format!("{name}.json"));
    let (text, origin) = if user.is_file() {
        (
            std::fs::read_to_string(&user).map_err(|e| format!("{}: {e}", user.display()))?,
            user.display().to_string(),
        )
    } else if let Some((_, t)) = BUILTIN.iter().find(|(n, _)| *n == name) {
        (t.to_string(), format!("built-in {name}"))
    } else {
        return Err(format!(
            "theme `{name}` not found (looked in {} and built-ins)",
            user.display()
        ));
    };
    let mut v: Value = serde_json::from_str(&text).map_err(|e| format!("{origin}: {e}"))?;
    if !v["colors"].is_object() {
        return Err(format!("{origin}: missing \"colors\" object"));
    }
    v["id"] = json!(name);
    Ok(v)
}

/// Attach `themes` to the output. Problems are returned as warnings; a
/// missing/broken theme falls back to the built-in default for that mode.
pub fn attach(paths: &Paths, output: &mut Value, state: &Value) -> Vec<String> {
    let mut warnings = Vec::new();
    let theme = &output["config"]["theme"];
    // theme.source = "matugen": generated from the wallpaper/an image/a colour;
    // on failure, warn and use the palettes below
    if theme["source"].as_str() == Some("matugen") {
        match crate::matugen::generate(paths, &theme["matugen"], state) {
            Ok((dark, light)) => {
                output["themes"] = json!({ "dark": dark, "light": light });
                return warnings;
            }
            Err(e) => warnings.push(format!("{e} (using theme.palette instead)")),
        }
    }
    let dark_name = theme["palette"]
        .as_str()
        .unwrap_or(DEFAULT_DARK)
        .to_string();
    let light_name = theme["light_palette"]
        .as_str()
        .unwrap_or(DEFAULT_LIGHT)
        .to_string();
    let mut get = |name: &str, fallback: &str| {
        load(paths, name).unwrap_or_else(|e| {
            warnings.push(e);
            load(paths, fallback).unwrap_or(Value::Null)
        })
    };
    let dark = get(&dark_name, DEFAULT_DARK);
    let light = get(&light_name, DEFAULT_LIGHT);
    output["themes"] = json!({ "dark": dark, "light": light });
    warnings
}

/// Names of all available themes (user + built-in).
pub fn list(paths: &Paths) -> Vec<String> {
    let mut names: Vec<String> = BUILTIN.iter().map(|(n, _)| n.to_string()).collect();
    if let Ok(dir) = std::fs::read_dir(paths.config.join("themes")) {
        for e in dir.flatten() {
            let p = e.path();
            if p.extension().is_some_and(|x| x == "json")
                && let Some(stem) = p.file_stem()
            {
                names.push(stem.to_string_lossy().into_owned());
            }
        }
    }
    names.sort();
    names.dedup();
    names
}
