//! Lua value -> JSON. Tables carrying the `qs.List` metatable (or plain
//! sequences) become arrays; functions/userdata are dropped.

use mlua::{Table, Value};
use serde_json::{Map, Number, Value as J};

const MAX_DEPTH: usize = 64;

pub fn to_json(v: &Value, list_mt: &Table) -> mlua::Result<J> {
    convert(v, list_mt, 0)
}

fn convert(v: &Value, list_mt: &Table, depth: usize) -> mlua::Result<J> {
    if depth > MAX_DEPTH {
        return Err(mlua::Error::runtime("config nested too deeply (cycle?)"));
    }
    Ok(match v {
        Value::Nil => J::Null,
        Value::Boolean(b) => J::Bool(*b),
        Value::Integer(i) => J::Number((*i).into()),
        Value::Number(n) => Number::from_f64(*n).map(J::Number).unwrap_or(J::Null),
        Value::String(s) => J::String(s.to_string_lossy()),
        Value::Table(t) => {
            let is_list = t
                .metatable()
                .is_some_and(|mt| mt.to_pointer() == list_mt.to_pointer());
            if is_list || is_sequence(t)? {
                let mut arr = Vec::new();
                for item in t.clone().sequence_values::<Value>() {
                    arr.push(convert(&item?, list_mt, depth + 1)?);
                }
                J::Array(arr)
            } else {
                let mut map = Map::new();
                for pair in t.clone().pairs::<Value, Value>() {
                    let (k, val) = pair?;
                    if matches!(
                        val,
                        Value::Function(_) | Value::UserData(_) | Value::Thread(_)
                    ) {
                        continue;
                    }
                    let key = match k {
                        Value::String(s) => s.to_string_lossy(),
                        Value::Integer(i) => i.to_string(),
                        Value::Number(n) => n.to_string(),
                        _ => continue,
                    };
                    map.insert(key, convert(&val, list_mt, depth + 1)?);
                }
                J::Object(map)
            }
        }
        _ => J::Null,
    })
}

fn is_sequence(t: &Table) -> mlua::Result<bool> {
    let n = t.raw_len();
    if n == 0 {
        return Ok(false);
    }
    let mut count = 0usize;
    for pair in t.clone().pairs::<Value, Value>() {
        pair?;
        count += 1;
    }
    Ok(count == n)
}

/// JSON -> Lua value (arrays become qs.List-less plain sequences).
pub fn from_json(lua: &mlua::Lua, v: &J) -> mlua::Result<Value> {
    Ok(match v {
        J::Null => Value::Nil,
        J::Bool(b) => Value::Boolean(*b),
        J::Number(n) => match n.as_i64() {
            Some(i) => Value::Integer(i),
            None => Value::Number(n.as_f64().unwrap_or(0.0)),
        },
        J::String(s) => Value::String(lua.create_string(s)?),
        J::Array(a) => {
            let t = lua.create_table_with_capacity(a.len(), 0)?;
            for (i, x) in a.iter().enumerate() {
                t.raw_set(i + 1, from_json(lua, x)?)?;
            }
            Value::Table(t)
        }
        J::Object(o) => {
            let t = lua.create_table_with_capacity(0, o.len())?;
            for (k, x) in o {
                t.raw_set(k.as_str(), from_json(lua, x)?)?;
            }
            Value::Table(t)
        }
    })
}
