//! The settings GUI's writer: edits settings.lua in place.
//!
//! settings.lua is plain data (`return { ... }`). A change sets or removes one
//! key path; only the text of that value is replaced (or a field inserted /
//! removed), so comments, ordering and formatting elsewhere are kept.
//! full_moon parses the file losslessly and gives byte positions to splice at.

use anyhow::{Context, Result, anyhow, bail};
use full_moon::ast::punctuated::Pair;
use full_moon::ast::{Expression, Field, LastStmt, TableConstructor};
use full_moon::node::Node;
use full_moon::tokenizer::TokenType;
use serde_json::Value as J;
use std::path::Path;

const NEW_FILE: &str = "-- grimshell settings — plain data.\n\
-- The settings GUI reads and rewrites this file; you can edit it by hand too.\n\
-- Anything not set here uses the built-in defaults (`grimshell dump` shows the result).\n\
-- Put logic, custom widgets and hooks in init.lua instead.\n\
return {\n}\n";

/// Set `keys` to `value` (None removes it, i.e. back to the default).
pub fn set(file: &Path, keys: &[String], value: Option<&J>) -> Result<()> {
    if keys.is_empty() {
        bail!("empty key path");
    }
    let src = match std::fs::read_to_string(file) {
        Ok(s) => s,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            if value.is_none() {
                return Ok(());
            }
            NEW_FILE.to_string()
        }
        Err(e) => return Err(e).with_context(|| format!("reading {}", file.display())),
    };
    let out = edit(&src, keys, value)?;
    if out == src {
        return Ok(());
    }
    if let Some(dir) = file.parent() {
        std::fs::create_dir_all(dir)?;
    }
    // write next to it and rename: the watcher never sees half a file
    let tmp = file.with_extension("lua.tmp");
    std::fs::write(&tmp, &out)?;
    std::fs::rename(&tmp, file)?;
    Ok(())
}

pub fn edit(src: &str, keys: &[String], value: Option<&J>) -> Result<String> {
    let ast = full_moon::parse(src).map_err(|errs| {
        anyhow!(
            "settings.lua doesn't parse: {}",
            errs.iter().map(|e| e.to_string()).collect::<Vec<_>>().join("; ")
        )
    })?;
    let root = match ast.nodes().last_stmt() {
        Some(LastStmt::Return(r)) => match r.returns().iter().next() {
            Some(Expression::TableConstructor(t)) => t,
            _ => bail!("settings.lua must `return {{ ... }}` (a table literal) for the GUI to edit it"),
        },
        _ => bail!("settings.lua must end with `return {{ ... }}`"),
    };
    let mut out = src.to_string();
    apply(&mut out, src, root, keys, value, 1)?;
    Ok(out)
}

fn start(n: &impl Node) -> usize {
    n.start_position().map(|p| p.bytes()).unwrap_or(0)
}
fn end(n: &impl Node) -> usize {
    n.end_position().map(|p| p.bytes()).unwrap_or(0)
}

fn field_key(f: &Field) -> Option<String> {
    match f {
        Field::NameKey { key, .. } => match key.token_type() {
            TokenType::Identifier { identifier } => Some(identifier.to_string()),
            _ => None,
        },
        Field::ExpressionKey { key, .. } => match &**key {
            Expression::String(t) => match t.token_type() {
                TokenType::StringLiteral { literal, .. } => Some(literal.to_string()),
                _ => None,
            },
            _ => None,
        },
        _ => None,
    }
}
fn field_value(f: &Field) -> Option<&Expression> {
    match f {
        Field::NameKey { value, .. } | Field::ExpressionKey { value, .. } => Some(value),
        _ => None,
    }
}

fn apply(out: &mut String, src: &str, t: &TableConstructor, keys: &[String], value: Option<&J>, depth: usize) -> Result<()> {
    let pairs: Vec<&Pair<Field>> = t.fields().pairs().collect();
    let found = pairs.iter().position(|p| field_key(p.value()).as_deref() == Some(keys[0].as_str()));

    if let Some(i) = found {
        let pair = pairs[i];
        let val = field_value(pair.value()).unwrap();
        if keys.len() > 1 {
            if let Expression::TableConstructor(inner) = val
                && !is_sequence_literal(inner)
            {
                return apply(out, src, inner, &keys[1..], value, depth + 1);
            }
            // a scalar (or a list) where a table is needed: replace it
            let Some(v) = value else { return Ok(()) };
            let text = lua_value(&nest(&keys[1..], v), depth);
            out.replace_range(start(val)..end(val), &text);
            return Ok(());
        }
        match value {
            Some(v) => out.replace_range(start(val)..end(val), &lua_value(v, depth)),
            None => remove_field(out, src, &pairs, i),
        }
        return Ok(());
    }

    let Some(v) = value else { return Ok(()) };
    let text = format!("{} = {}", lua_key(&keys[0]), lua_value(&nest(&keys[1..], v), depth));
    insert_field(out, src, t, &pairs, &text, depth);
    Ok(())
}

fn nest(keys: &[String], v: &J) -> J {
    keys.iter().rev().fold(v.clone(), |acc, k| {
        let mut m = serde_json::Map::new();
        m.insert(k.clone(), acc);
        J::Object(m)
    })
}

fn is_sequence_literal(t: &TableConstructor) -> bool {
    t.fields().iter().next().is_some() && t.fields().iter().all(|f| matches!(f, Field::NoKey(_)))
}

fn line_start(s: &str, at: usize) -> usize {
    s[..at].rfind('\n').map(|i| i + 1).unwrap_or(0)
}
fn line_end(s: &str, at: usize) -> usize {
    s[at..].find('\n').map(|i| at + i).unwrap_or(s.len())
}
fn indent_of(s: &str, at: usize) -> String {
    let ls = line_start(s, at);
    s[ls..].chars().take_while(|c| *c == ' ' || *c == '\t').collect()
}

fn remove_field(out: &mut String, src: &str, pairs: &[&Pair<Field>], i: usize) {
    let pair = pairs[i];
    let a = start(pair.value());
    let mut b = pair.punctuation().map(|p| end(p)).unwrap_or_else(|| end(pair.value()));
    // the last field without a comma: drop the previous field's comma instead
    let mut a2 = a;
    if pair.punctuation().is_none()
        && i > 0
        && let Some(c) = pairs[i - 1].punctuation()
    {
        a2 = start(c);
    }
    // alone on its line (plus a trailing comment)? take the whole line
    let ls = line_start(src, a);
    let le = line_end(src, b);
    let before = &src[ls..a];
    let after = src[b..le].trim();
    if before.trim().is_empty() && (after.is_empty() || after.starts_with("--")) && a2 == a {
        let le = if le < src.len() { le + 1 } else { le };
        out.replace_range(ls..le, "");
        return;
    }
    if a2 != a {
        b = end(pair.value());
    } else {
        // `{ a = 1, b = 2 }` minus a: also take the space after the comma
        while src[b..].starts_with(' ') && src[..a2].ends_with(' ') {
            b += 1;
        }
    }
    out.replace_range(a2..b, "");
}

fn insert_field(out: &mut String, src: &str, t: &TableConstructor, pairs: &[&Pair<Field>], text: &str, depth: usize) {
    let (open, close) = t.braces().tokens();
    let close_at = start(close);
    let multiline = src[end(open)..close_at].contains('\n');
    if multiline {
        // own line before the closing brace, indented like the siblings
        let indent = match pairs.first() {
            Some(p) => indent_of(src, start(p.value())),
            None => format!("{}  ", indent_of(src, close_at)),
        };
        let ls = line_start(src, close_at);
        let brace_alone = src[ls..close_at].trim().is_empty();
        let mut insert = String::new();
        let mut at = if brace_alone { ls } else { close_at };
        if let Some(last) = pairs.last()
            && last.punctuation().is_none()
        {
            // add the missing comma after the last field (before any comment)
            let e = end(last.value());
            out.insert(e, ',');
            if at > e {
                at += 1;
            }
        }
        if !brace_alone {
            insert.push('\n');
        }
        insert.push_str(&format!("{indent}{text},\n"));
        if !brace_alone {
            insert.push_str(&indent_of(src, close_at));
        }
        let _ = depth;
        out.insert_str(at, &insert);
    } else {
        match pairs.last() {
            Some(last) => {
                let e = last.punctuation().map(|p| end(p)).unwrap_or_else(|| end(last.value()));
                let sep = if last.punctuation().is_some() { " " } else { ", " };
                out.insert_str(e, &format!("{sep}{text}"));
            }
            None => out.replace_range(end(open)..close_at, &format!(" {text} ")),
        }
    }
}

// ------------------------------------------------------------------ JSON -> Lua

const KEYWORDS: &[&str] = &[
    "and", "break", "do", "else", "elseif", "end", "false", "for", "function", "goto", "if", "in", "local", "nil", "not",
    "or", "repeat", "return", "then", "true", "until", "while",
];

fn lua_key(k: &str) -> String {
    let ident = k.chars().next().is_some_and(|c| c.is_ascii_alphabetic() || c == '_')
        && k.chars().all(|c| c.is_ascii_alphanumeric() || c == '_')
        && !KEYWORDS.contains(&k);
    if ident { k.to_string() } else { format!("[{}]", lua_string(k)) }
}

fn lua_string(s: &str) -> String {
    let mut o = String::from("\"");
    for c in s.chars() {
        match c {
            '"' => o.push_str("\\\""),
            '\\' => o.push_str("\\\\"),
            '\n' => o.push_str("\\n"),
            '\t' => o.push_str("\\t"),
            c if (c as u32) < 0x20 => o.push_str(&format!("\\{}", c as u32)),
            c => o.push(c),
        }
    }
    o.push('"');
    o
}

fn lua_number(n: &serde_json::Number) -> String {
    if let Some(i) = n.as_i64() {
        return i.to_string();
    }
    let f = n.as_f64().unwrap_or(0.0);
    if f.fract() == 0.0 && f.abs() < 1e15 {
        return format!("{}", f as i64);
    }
    // shortest form that reads back the same, without float noise like 0.30000000000000004
    let r = (f * 1e6).round() / 1e6;
    format!("{r}")
}

/// A Lua literal for a JSON value; `depth` is the nesting (for line breaks).
pub fn lua_value(v: &J, depth: usize) -> String {
    match v {
        J::Null => "nil".into(),
        J::Bool(b) => b.to_string(),
        J::Number(n) => lua_number(n),
        J::String(s) => lua_string(s),
        J::Array(a) => {
            let items: Vec<String> = a.iter().map(|x| lua_value(x, depth + 1)).collect();
            wrap(&items, depth)
        }
        J::Object(m) => {
            // bar items: { "clock", format = … } with the id first
            let mut items = Vec::new();
            if let Some(J::String(id)) = m.get("id") {
                items.push(lua_string(id));
            }
            for (k, x) in m {
                if k == "id" && x.is_string() {
                    continue;
                }
                items.push(format!("{} = {}", lua_key(k), lua_value(x, depth + 1)));
            }
            wrap(&items, depth)
        }
    }
}

fn wrap(items: &[String], depth: usize) -> String {
    if items.is_empty() {
        return "{}".into();
    }
    let inline = format!("{{ {} }}", items.join(", "));
    if inline.len() + depth * 2 <= 90 && !inline.contains('\n') {
        return inline;
    }
    let pad = "  ".repeat(depth + 1);
    let mut s = String::from("{\n");
    for it in items {
        s.push_str(&format!("{pad}{it},\n"));
    }
    s.push_str(&"  ".repeat(depth));
    s.push('}');
    s
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn k(p: &str) -> Vec<String> {
        p.split('.').map(String::from).collect()
    }
    const SRC: &str = "-- header\nreturn {\n  theme = {\n    palette = \"catppuccin-mocha\", -- dark\n    mode = \"dark\",\n  },\n\n  bar = {\n    height = 34,\n    right = { \"tray\", \"power\" },\n  },\n}\n";

    #[test]
    fn replace_keeps_comments() {
        let out = edit(SRC, &k("theme.palette"), Some(&json!("nord"))).unwrap();
        assert!(out.contains("palette = \"nord\", -- dark"));
        assert!(out.starts_with("-- header\n"));
    }
    #[test]
    fn insert_nested() {
        let out = edit(SRC, &k("theme.look.bar"), Some(&json!(0.5))).unwrap();
        assert!(out.contains("    look = { bar = 0.5 },\n  },"), "{out}");
        let out = edit(SRC, &k("osd.timeout"), Some(&json!(900))).unwrap();
        assert!(out.contains("  osd = { timeout = 900 },\n}"), "{out}");
    }
    #[test]
    fn insert_into_inline_and_empty() {
        let s = "return { a = { x = 1 }, b = {} }";
        assert_eq!(edit(s, &k("a.y"), Some(&json!(true))).unwrap(), "return { a = { x = 1, y = true }, b = {} }");
        assert_eq!(edit(s, &k("b.z"), Some(&json!("q"))).unwrap(), "return { a = { x = 1 }, b = { z = \"q\" } }");
    }
    #[test]
    fn remove_line() {
        let out = edit(SRC, &k("theme.mode"), None).unwrap();
        assert!(!out.contains("mode"));
        assert!(out.contains("palette = \"catppuccin-mocha\", -- dark\n  },"), "{out}");
        let s = "return { a = 1, b = 2 }";
        assert_eq!(edit(s, &k("b"), None).unwrap(), "return { a = 1 }");
        assert_eq!(edit(s, &k("a"), None).unwrap(), "return { b = 2 }");
    }
    #[test]
    fn lists_and_items() {
        let out = edit(SRC, &k("bar.right"), Some(&json!(["tray", {"id": "clock", "format": "%H:%M"}]))).unwrap();
        assert!(out.contains("right = { \"tray\", { \"clock\", format = \"%H:%M\" } },"), "{out}");
        // missing comma on the last field
        let s = "return {\n  a = 1\n}\n";
        assert_eq!(edit(s, &k("b"), Some(&json!(2))).unwrap(), "return {\n  a = 1,\n  b = 2,\n}\n");
    }
    #[test]
    fn numbers() {
        assert_eq!(lua_value(&json!(0.30000000000000004), 0), "0.3");
        assert_eq!(lua_value(&json!(5.0), 0), "5");
        assert_eq!(lua_value(&json!({"end": 1}), 0), "{ [\"end\"] = 1 }");
    }
    #[test]
    fn result_parses_and_new_file() {
        let out = edit(NEW_FILE, &k("bar.height"), Some(&json!(30))).unwrap();
        assert!(full_moon::parse(&out).is_ok());
        assert!(out.contains("  bar = { height = 30 },\n}"), "{out}");
    }
}
