//! Runtime state that should survive restarts but is not configuration:
//! e.g. the light/dark toggle, the chosen wallpaper. Lives in
//! `$XDG_STATE_HOME/qs-desktop/state.json` (never in the stow-managed config).

use crate::Paths;
use serde_json::{Map, Value};

pub fn load(paths: &Paths) -> Value {
    std::fs::read_to_string(paths.state_file())
        .ok()
        .and_then(|t| serde_json::from_str::<Value>(&t).ok())
        .filter(Value::is_object)
        .unwrap_or_else(|| Value::Object(Map::new()))
}

/// Set (or with `null`, remove) a top-level key and write the file atomically.
pub fn set(paths: &Paths, key: &str, value: Value) -> std::io::Result<Value> {
    let mut state = load(paths);
    let obj = state.as_object_mut().expect("state is an object");
    if value.is_null() {
        obj.remove(key);
    } else {
        obj.insert(key.to_string(), value);
    }
    let file = paths.state_file();
    if let Some(dir) = file.parent() {
        std::fs::create_dir_all(dir)?;
    }
    let tmp = file.with_extension("json.tmp");
    std::fs::write(&tmp, serde_json::to_string_pretty(&state)?)?;
    std::fs::rename(&tmp, &file)?;
    Ok(state)
}
