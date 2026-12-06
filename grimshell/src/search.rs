//! File-name and content search over the spotlight roots, powered by fff.
//!
//! Each root gets an fff `FilePicker` (background scan + file watcher). The
//! daemon forwards `{"type":"search"}` requests to one worker thread that only
//! runs the newest request and aborts a running grep when a newer one arrives.

use fff_search::file_picker::FilePicker;
use fff_search::grep::{GrepMode, GrepSearchOptions, parse_grep_query};
use fff_search::{
    FilePickerOptions, FuzzySearchOptions, PaginationArgs, QueryParser, SharedFilePicker,
    SharedFrecency,
};
use serde_json::{Value, json};
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{self, Receiver, Sender};
use std::sync::{Arc, Mutex};
use std::time::Duration;

pub struct Root {
    picker: SharedFilePicker,
    base: PathBuf,
    /// how paths are shown: "~" for $HOME, otherwise the base itself
    display: String,
}

#[derive(Clone, Debug)]
pub struct Request {
    pub id: u64,
    pub query: String,
    /// "files" and/or "content"
    pub categories: Vec<String>,
    pub limit: usize,
    /// keep fff's typo-tolerant matches (otherwise only tight matches)
    pub typos: bool,
}

pub struct Search {
    roots: Vec<Root>,
}

/// Expand a leading `~` and make the path absolute.
pub fn expand(path: &str) -> PathBuf {
    let home = std::env::var_os("HOME").map(PathBuf::from).unwrap_or_default();
    match path.strip_prefix('~') {
        Some(rest) => home.join(rest.trim_start_matches('/')),
        None => PathBuf::from(path),
    }
}

impl Search {
    /// Start indexing every root in the background (returns immediately).
    pub fn start(roots: &[PathBuf]) -> Search {
        let home = std::env::var_os("HOME").map(PathBuf::from);
        let roots = roots
            .iter()
            .filter(|p| p.is_dir())
            .filter_map(|base| {
                let picker = SharedFilePicker::default();
                let options = FilePickerOptions {
                    base_path: base.to_string_lossy().into_owned(),
                    enable_home_dir_scanning: true,
                    watch: true,
                    ..Default::default()
                };
                if let Err(e) =
                    FilePicker::new_with_shared_state(picker.clone(), SharedFrecency::default(), options)
                {
                    crate::log("warn", format!("search: cannot index {}: {e}", base.display()));
                    return None;
                }
                let display = if home.as_deref() == Some(base.as_path()) {
                    "~".to_string()
                } else {
                    base.to_string_lossy().into_owned()
                };
                Some(Root {
                    picker,
                    base: base.clone(),
                    display,
                })
            })
            .collect();
        Search { roots }
    }

    pub fn wait_for_scan(&self, timeout: Duration) {
        for r in &self.roots {
            r.picker.wait_for_scan(timeout);
        }
    }

    pub fn indexing(&self) -> bool {
        self.roots.iter().any(|r| {
            r.picker
                .read()
                .ok()
                .and_then(|g| g.as_ref().map(|p| p.is_scan_active()))
                .unwrap_or(true)
        })
    }

    fn show(&self, root: &Root, rel: &str) -> String {
        if rel.is_empty() {
            root.display.clone()
        } else {
            format!("{}/{}", root.display, rel)
        }
    }

    /// Fuzzy file-name search across all roots, best first.
    pub fn files(&self, query: &str, limit: usize, typos: bool) -> Vec<Value> {
        let parser = QueryParser::default();
        let parsed = parser.parse(query);
        let mut out: Vec<(i64, Value)> = Vec::new();
        for root in &self.roots {
            let Ok(guard) = root.picker.read() else { continue };
            let Some(picker) = guard.as_ref() else { continue };
            let res = picker.fuzzy_search(
                &parsed,
                None,
                FuzzySearchOptions {
                    max_threads: 0,
                    current_file: None,
                    project_path: None,
                    combo_boost_score_multiplier: 0,
                    min_combo_count: 0,
                    pagination: PaginationArgs { offset: 0, limit },
                },
            );
            for (item, score) in res.items.iter().zip(res.scores.iter()) {
                let rel = item.relative_path(picker);
                if !typos && !tight(&item.file_name(picker), &rel, query) {
                    continue;
                }
                let dir = item.dir_str(picker);
                out.push((
                    score.total as i64,
                    json!({
                        "path": root.base.join(&rel),
                        "name": item.file_name(picker),
                        "dir": self.show(root, dir.trim_end_matches('/')),
                    }),
                ));
            }
        }
        out.sort_by(|a, b| b.0.cmp(&a.0));
        out.into_iter().take(limit).map(|(_, v)| v).collect()
    }

    /// Plain-text (smart case) content search; one row per matching line.
    pub fn content(&self, query: &str, limit: usize, abort: Arc<AtomicBool>) -> Vec<Value> {
        let parsed = parse_grep_query(query);
        let options = GrepSearchOptions {
            max_file_size: 4 * 1024 * 1024,
            max_matches_per_file: 3,
            smart_case: true,
            casing: None,
            file_offset: 0,
            page_limit: limit,
            mode: GrepMode::PlainText,
            time_budget_ms: 1500,
            enforce_time_budget: true,
            before_context: 0,
            after_context: 0,
            classify_definitions: Default::default(),
            trim_whitespace: true,
            abort_signal: Some(abort.clone()),
        };
        let mut out = Vec::new();
        for root in &self.roots {
            if abort.load(Ordering::Relaxed) || out.len() >= limit {
                break;
            }
            let Ok(guard) = root.picker.read() else { continue };
            let Some(picker) = guard.as_ref() else { continue };
            let res = picker.grep(&parsed, &options);
            for m in &res.matches {
                let Some(file) = res.files.get(m.file_index) else { continue };
                let rel = file.relative_path(picker);
                let dir = file.dir_str(picker);
                out.push(json!({
                    "path": root.base.join(&rel),
                    "name": file.file_name(picker),
                    "dir": self.show(root, dir.trim_end_matches('/')),
                    "line": m.line_number,
                    "text": m.line_content,
                    "ranges": m.match_byte_offsets.iter().map(|(s, e)| [*s, *e]).collect::<Vec<_>>(),
                }));
                if out.len() >= limit {
                    break;
                }
            }
        }
        out
    }

    pub fn run(&self, req: &Request, abort: Arc<AtomicBool>) -> Value {
        let q = req.query.trim();
        let wants = |c: &str| req.categories.iter().any(|x| x == c);
        let files = if wants("files") && !q.is_empty() {
            self.files(q, req.limit, req.typos)
        } else {
            vec![]
        };
        // grep needs a few characters to be useful (and cheap)
        let content = if wants("content") && q.chars().count() >= 3 && !abort.load(Ordering::Relaxed) {
            self.content(q, req.limit, abort)
        } else {
            vec![]
        };
        json!({
            "type": "search",
            "id": req.id,
            "query": req.query,
            "files": files,
            "content": content,
            "indexing": self.indexing(),
        })
    }
}

/// Worker thread: runs only the newest request; `submit` aborts the running one.
pub struct Worker {
    tx: Sender<Request>,
    abort: Arc<Mutex<Arc<AtomicBool>>>,
}

impl Worker {
    pub fn spawn(roots: Vec<PathBuf>) -> Worker {
        let (tx, rx): (Sender<Request>, Receiver<Request>) = mpsc::channel();
        let abort = Arc::new(Mutex::new(Arc::new(AtomicBool::new(false))));
        let abort2 = abort.clone();
        std::thread::spawn(move || {
            let search = Search::start(&roots);
            while let Ok(mut req) = rx.recv() {
                // skip to the newest pending request
                while let Ok(newer) = rx.try_recv() {
                    req = newer;
                }
                // the first scan is fast for a normal home (tens of ms); give it a moment
                search.wait_for_scan(Duration::from_secs(3));
                let flag = abort2.lock().map(|f| f.clone()).unwrap_or_default();
                let result = search.run(&req, flag.clone());
                if !flag.load(Ordering::Relaxed) {
                    crate::emit(result);
                }
            }
        });
        Worker { tx, abort }
    }

    pub fn submit(&self, req: Request) {
        if let Ok(mut current) = self.abort.lock() {
            current.store(true, Ordering::Relaxed);
            *current = Arc::new(AtomicBool::new(false));
        }
        let _ = self.tx.send(req);
    }
}

/// `grimshell search <query> [root…]`: one-shot search for testing/benchmarks.
pub fn cli(args: &[String]) -> anyhow::Result<()> {
    let Some(query) = args.first() else {
        anyhow::bail!("usage: grimshell search <query> [root…]");
    };
    let roots: Vec<PathBuf> = if args.len() > 1 {
        args[1..].iter().map(|r| expand(r)).collect()
    } else {
        vec![expand("~")]
    };
    let t = std::time::Instant::now();
    let search = Search::start(&roots);
    search.wait_for_scan(Duration::from_secs(120));
    let total: usize = search
        .roots
        .iter()
        .filter_map(|r| r.picker.read().ok().and_then(|g| g.as_ref().map(|p| p.get_files().len())))
        .sum();
    eprintln!("indexed {total} files in {:?}", t.elapsed());
    let t = std::time::Instant::now();
    let files = search.files(query, 10, false);
    eprintln!("files: {:?}", t.elapsed());
    for f in &files {
        println!("F {}/{}", f["dir"].as_str().unwrap_or(""), f["name"].as_str().unwrap_or(""));
    }
    let t = std::time::Instant::now();
    let content = search.content(query, 10, Arc::new(AtomicBool::new(false)));
    eprintln!("content: {:?}", t.elapsed());
    for c in &content {
        println!("C {}/{}:{}  {}", c["dir"].as_str().unwrap_or(""), c["name"].as_str().unwrap_or(""), c["line"], c["text"].as_str().unwrap_or(""));
    }
    Ok(())
}

static WORKER: Mutex<Option<(Vec<PathBuf>, Worker)>> = Mutex::new(None);

/// Queue a search; (re)starts the worker when the configured roots change.
pub fn request(roots: Vec<PathBuf>, req: Request) {
    let Ok(mut slot) = WORKER.lock() else { return };
    if slot.as_ref().is_none_or(|(r, _)| *r != roots) {
        *slot = Some((roots.clone(), Worker::spawn(roots)));
    }
    if let Some((_, worker)) = slot.as_ref() {
        worker.submit(req);
    }
}

/// spotlight.roots from the config output (defaults to ~).
pub fn roots_from(config: &Value) -> Vec<PathBuf> {
    let roots: Vec<PathBuf> = config["spotlight"]["roots"]
        .as_array()
        .map(|a| a.iter().filter_map(Value::as_str).map(expand).collect())
        .unwrap_or_default();
    if roots.is_empty() { vec![expand("~")] } else { roots }
}

/// Parse a `{"type":"search", id, query, categories?, limit?}` command.
pub fn parse_request(msg: &Value) -> Request {
    Request {
        id: msg["id"].as_u64().unwrap_or(0),
        query: msg["query"].as_str().unwrap_or_default().to_string(),
        categories: msg["categories"]
            .as_array()
            .map(|a| a.iter().filter_map(Value::as_str).map(String::from).collect())
            .unwrap_or_else(|| vec!["files".into(), "content".into()]),
        limit: msg["limit"].as_u64().unwrap_or(50).clamp(1, 500) as usize,
        typos: msg["typos"].as_bool().unwrap_or(false),
    }
}

/// Every query word must be in the path, or an in-order tight match in the
/// file name ("nrkdl" → niri.kdl, but not "niri" → resolve.nix).
fn tight(name: &str, rel: &str, query: &str) -> bool {
    let name = name.to_lowercase();
    let rel = rel.to_lowercase();
    query.to_lowercase().split_whitespace().all(|word| {
        if rel.contains(word) {
            return true;
        }
        let chars: Vec<char> = word.chars().collect();
        let (mut j, mut first, mut last) = (0, None, 0);
        for (k, c) in name.chars().enumerate() {
            if j < chars.len() && c == chars[j] {
                first.get_or_insert(k);
                last = k;
                j += 1;
            }
        }
        j == chars.len() && first.is_some_and(|f| last - f < chars.len() * 2)
    })
}

#[cfg(test)]
mod tests {
    use super::tight;

    #[test]
    fn tight_matches() {
        assert!(tight("niri.kdl", "dev/niri.kdl", "niri"));
        assert!(tight("niri.kdl", "dev/niri.kdl", "nrkdl"));
        assert!(tight("Niri.qml", "shell/services/Niri.qml", "services niri"));
        assert!(!tight("resolve.nix", "nix/resolve.nix", "niri"));
        assert!(!tight("ConfigErrorIndicator.qml", "bar/ConfigErrorIndicator.qml", "niri"));
        assert!(!tight("file-format.md", "docs/file-format.md", "firef"));
    }
}
