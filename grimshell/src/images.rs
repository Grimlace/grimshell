//! Scaled image cache: screen-sized wallpapers and grid thumbnails, so the
//! shell never decodes an 8K original at startup.
//!
//! stdin:  {"type":"image","id":n,"path":"/…/wall.jpg","width":1920,"height":1080,"priority":bool}
//! stdout: {"type":"image","id":n,"path":"/…/wall.jpg","file":"/…/cache.jpg"}
//!
//! The copy *covers* width×height (aspect kept, nothing cropped), so it works
//! for fill / fit / stretch. Images already that small come back as `path`.
//! Cached by path + size + mtime in $XDG_CACHE_HOME/grimshell/images; hits
//! answer immediately, misses are made on two background threads
//! (`priority` jumps the queue: the wallpaper itself before thumbnails).

use crate::emit;
use image::imageops::FilterType;
use serde_json::{Value, json};
use std::collections::VecDeque;
use std::hash::{DefaultHasher, Hash, Hasher};
use std::path::{Path, PathBuf};
use std::sync::{Condvar, Mutex, OnceLock};

struct Job {
    id: Value,
    path: PathBuf,
    w: u32,
    h: u32,
    out: PathBuf,
}

struct Queue {
    jobs: Mutex<VecDeque<Job>>,
    ready: Condvar,
}

static QUEUE: OnceLock<&'static Queue> = OnceLock::new();

fn queue() -> &'static Queue {
    QUEUE.get_or_init(|| {
        let q: &'static Queue = Box::leak(Box::new(Queue {
            jobs: Mutex::new(VecDeque::new()),
            ready: Condvar::new(),
        }));
        for _ in 0..2 {
            std::thread::spawn(move || {
                loop {
                    let job = {
                        let mut jobs = q.jobs.lock().unwrap();
                        loop {
                            if let Some(j) = jobs.pop_front() {
                                break j;
                            }
                            jobs = q.ready.wait(jobs).unwrap();
                        }
                    };
                    let file = match make(&job) {
                        Ok(f) => f,
                        Err(e) => {
                            crate::log("warn", format!("image cache: {}: {e}", job.path.display()));
                            job.path.clone()
                        }
                    };
                    reply(&job.id, &job.path, &file);
                }
            });
        }
        q
    })
}

fn reply(id: &Value, path: &Path, file: &Path) {
    emit(json!({ "type": "image", "id": id, "path": path, "file": file }));
}

fn key(path: &Path, w: u32, h: u32) -> Option<String> {
    let meta = std::fs::metadata(path).ok()?;
    let mtime = meta
        .modified()
        .ok()?
        .duration_since(std::time::UNIX_EPOCH)
        .ok()?
        .as_nanos();
    let mut hs = DefaultHasher::new();
    (path, meta.len(), mtime, w, h).hash(&mut hs);
    Some(format!("{:016x}", hs.finish()))
}

fn make(job: &Job) -> Result<PathBuf, String> {
    let img = image::ImageReader::open(&job.path)
        .map_err(|e| e.to_string())?
        .with_guessed_format()
        .map_err(|e| e.to_string())?
        .decode()
        .map_err(|e| e.to_string())?;
    let (iw, ih) = (img.width().max(1), img.height().max(1));
    let scale = (job.w as f64 / iw as f64).max(job.h as f64 / ih as f64);
    if scale >= 1.0 {
        return Ok(job.path.clone()); // already small enough
    }
    let (tw, th) = (
        ((iw as f64 * scale).round() as u32).max(1),
        ((ih as f64 * scale).round() as u32).max(1),
    );
    // big reductions: cheap box pass first, then a good filter for the last 2x
    let img = if iw > tw * 4 {
        img.thumbnail(tw * 2, th * 2)
    } else {
        img
    };
    let small = img.resize_exact(tw, th, FilterType::CatmullRom).into_rgb8();
    std::fs::create_dir_all(job.out.parent().unwrap()).map_err(|e| e.to_string())?;
    let tmp = job.out.with_extension("tmp");
    let mut f = std::io::BufWriter::new(std::fs::File::create(&tmp).map_err(|e| e.to_string())?);
    image::codecs::jpeg::JpegEncoder::new_with_quality(&mut f, 92)
        .encode_image(&small)
        .map_err(|e| e.to_string())?;
    drop(f);
    std::fs::rename(&tmp, &job.out).map_err(|e| e.to_string())?;
    Ok(job.out.clone())
}

pub fn request(cache: &Path, msg: &Value) {
    let id = msg["id"].clone();
    let Some(path) = msg["path"].as_str().map(PathBuf::from) else {
        return;
    };
    let (w, h) = (
        msg["width"].as_u64().unwrap_or(0).clamp(1, 16384) as u32,
        msg["height"].as_u64().unwrap_or(0).clamp(1, 16384) as u32,
    );
    let Some(k) = key(&path, w, h) else {
        // missing file: answer with the path, the shell shows its own error state
        return reply(&id, &path, &path);
    };
    let out = cache.join("images").join(format!("{k}.jpg"));
    if out.exists() {
        return reply(&id, &path, &out);
    }
    let q = queue();
    let job = Job {
        id,
        path,
        w,
        h,
        out,
    };
    let mut jobs = q.jobs.lock().unwrap();
    if msg["priority"].as_bool().unwrap_or(false) {
        jobs.push_front(job);
    } else {
        jobs.push_back(job);
    }
    q.ready.notify_one();
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn scales_to_cover() {
        let dir = std::env::temp_dir().join(format!("grimshell-img-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let src = dir.join("big.png");
        image::RgbImage::new(800, 400).save(&src).unwrap();
        let job = Job {
            id: json!(1),
            path: src.clone(),
            w: 100,
            h: 100,
            out: dir.join("out.jpg"),
        };
        let f = make(&job).unwrap();
        let img = image::open(&f).unwrap();
        assert_eq!((img.width(), img.height()), (200, 100)); // covers 100×100
        // already small: the original comes back
        let job = Job { w: 1000, h: 1000, ..job };
        assert_eq!(make(&job).unwrap(), src);
        let _ = std::fs::remove_dir_all(dir);
    }
}
