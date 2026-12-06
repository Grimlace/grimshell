//! Local calendar: every `*.ics` file in the calendar folder
//! (`calendar.dir`, default `$XDG_DATA_HOME/grimshell/calendar`).
//!
//! Reads any iCalendar file (exports from other apps work: TZID, all-day,
//! RRULE/EXDATE, RECURRENCE-ID overrides). Events made in the shell are written
//! one per file (`<uid>.ics`, PRODID grimshell); only those can be edited or
//! deleted from the shell, other files are read-only.
//!
//! stdin:  {"type":"calendar","id":n,"from":"2026-12-01","to":"2027-01-31"}
//!         {"type":"calendar_save","uid":"…"?,"title","start":"2026-12-06T16:30","end":"…",
//!          "all_day":bool,"location"?,"repeat":"none|daily|weekly|monthly|yearly"}
//!         {"type":"calendar_delete","uid":"…"}
//!         {"type":"zones","id":n,"zones":["UTC","Europe/Madrid"]}
//! stdout: {"type":"calendar","id":n,"events":[{uid,title,location,description,start,end,
//!          all_day,recurring,editable}]}   (local time, "YYYY-MM-DDTHH:MM:SS"; all-day: dates,
//!                                          end exclusive)
//!         {"type":"calendar_changed"}  (files changed; ask again)
//!         {"type":"zones","id":n,"zones":[{zone,name,offset}]}  (offset: seconds east of UTC)

use chrono::{
    DateTime, Duration, Local, NaiveDate, NaiveDateTime, NaiveTime, Offset, TimeZone, Utc,
};
use rrule::{RRule, Tz, Unvalidated};
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};

const PRODID: &str = "-//grimshell//calendar//EN";

#[derive(Clone, Debug)]
struct Prop {
    name: String,
    params: HashMap<String, String>,
    value: String,
}

#[derive(Debug, Clone)]
struct VEvent {
    props: Vec<Prop>,
}

impl VEvent {
    fn get(&self, name: &str) -> Option<&Prop> {
        self.props.iter().find(|p| p.name == name)
    }
    fn all(&self, name: &str) -> impl Iterator<Item = &Prop> {
        self.props.iter().filter(move |p| p.name == name)
    }
    fn text(&self, name: &str) -> String {
        self.get(name).map(|p| unescape(&p.value)).unwrap_or_default()
    }
}

/// A point in time as written in the file.
#[derive(Clone, Copy, Debug, PartialEq)]
enum When {
    Date(NaiveDate),
    Time(DateTime<Tz>),
}

impl When {
    fn as_dt(self) -> DateTime<Tz> {
        match self {
            // all-day: midnight UTC, so recurrence never shifts the date
            When::Date(d) => Tz::UTC.from_utc_datetime(&d.and_time(NaiveTime::MIN)),
            When::Time(t) => t,
        }
    }
}

fn unfold(text: &str) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for line in text.split('\n') {
        let line = line.strip_suffix('\r').unwrap_or(line);
        if (line.starts_with(' ') || line.starts_with('\t')) && !out.is_empty() {
            out.last_mut().unwrap().push_str(&line[1..]);
        } else {
            out.push(line.to_string());
        }
    }
    out
}

fn parse_line(line: &str) -> Option<Prop> {
    // name;param=value;param="v:al":value — split at the first ':' outside quotes
    let mut quoted = false;
    let colon = line.char_indices().find_map(|(i, c)| match c {
        '"' => {
            quoted = !quoted;
            None
        }
        ':' if !quoted => Some(i),
        _ => None,
    })?;
    let (head, value) = (&line[..colon], &line[colon + 1..]);
    let mut parts = head.split(';');
    let name = parts.next()?.trim().to_ascii_uppercase();
    let params = parts
        .filter_map(|p| p.split_once('='))
        .map(|(k, v)| (k.to_ascii_uppercase(), v.trim_matches('"').to_string()))
        .collect();
    Some(Prop {
        name,
        params,
        value: value.to_string(),
    })
}

fn events_in(text: &str) -> Vec<VEvent> {
    let mut out = Vec::new();
    let mut cur: Option<VEvent> = None;
    let mut depth = 0; // nested components inside VEVENT (VALARM)
    for line in unfold(text) {
        let Some(p) = parse_line(&line) else { continue };
        match (p.name.as_str(), p.value.trim().to_ascii_uppercase().as_str()) {
            ("BEGIN", "VEVENT") => {
                cur = Some(VEvent { props: Vec::new() });
                depth = 0;
            }
            ("END", "VEVENT") => out.extend(cur.take()),
            ("BEGIN", _) if cur.is_some() => depth += 1,
            ("END", _) if cur.is_some() => depth -= 1,
            _ => {
                if let (Some(ev), 0) = (cur.as_mut(), depth) {
                    ev.props.push(p);
                }
            }
        }
    }
    out
}

fn unescape(s: &str) -> String {
    let mut out = String::new();
    let mut it = s.chars();
    while let Some(c) = it.next() {
        if c == '\\' {
            match it.next() {
                Some('n' | 'N') => out.push('\n'),
                Some(o) => out.push(o),
                None => {}
            }
        } else {
            out.push(c);
        }
    }
    out
}

fn escape(s: &str) -> String {
    s.replace('\\', "\\\\")
        .replace(';', "\\;")
        .replace(',', "\\,")
        .replace('\n', "\\n")
}

fn local_tz() -> Tz {
    Tz::Local(Local)
}

fn parse_when(p: &Prop) -> Option<When> {
    let v = p.value.trim();
    if p.params.get("VALUE").is_some_and(|x| x.eq_ignore_ascii_case("DATE")) || v.len() == 8 {
        return NaiveDate::parse_from_str(v, "%Y%m%d").ok().map(When::Date);
    }
    if let Some(utc) = v.strip_suffix('Z') {
        let n = NaiveDateTime::parse_from_str(utc, "%Y%m%dT%H%M%S").ok()?;
        return Some(When::Time(Tz::UTC.from_utc_datetime(&n)));
    }
    let n = NaiveDateTime::parse_from_str(v, "%Y%m%dT%H%M%S").ok()?;
    let tz = p
        .params
        .get("TZID")
        .and_then(|id| id.trim_start_matches('/').parse::<chrono_tz::Tz>().ok())
        .map(Tz::Tz)
        .unwrap_or_else(local_tz);
    tz.from_local_datetime(&n).earliest().map(When::Time)
}

/// RFC 5545 duration: P1D, PT1H30M, P2W, -PT15M
fn parse_duration(s: &str) -> Option<Duration> {
    let s = s.trim();
    let (neg, s) = match s.strip_prefix('-') {
        Some(r) => (true, r),
        None => (false, s.strip_prefix('+').unwrap_or(s)),
    };
    let s = s.strip_prefix('P')?;
    let mut total = Duration::zero();
    let mut num = String::new();
    for c in s.chars() {
        match c {
            '0'..='9' => num.push(c),
            'T' => {}
            u => {
                let n: i64 = num.parse().ok()?;
                num.clear();
                total += match u {
                    'W' => Duration::weeks(n),
                    'D' => Duration::days(n),
                    'H' => Duration::hours(n),
                    'M' => Duration::minutes(n),
                    'S' => Duration::seconds(n),
                    _ => return None,
                };
            }
        }
    }
    Some(if neg { -total } else { total })
}

fn fmt_local(dt: DateTime<Tz>) -> String {
    dt.with_timezone(&Local)
        .naive_local()
        .format("%Y-%m-%dT%H:%M:%S")
        .to_string()
}

struct Source {
    uid: String,
    title: String,
    location: String,
    description: String,
    start: When,
    duration: Duration,
    rrule: Option<String>,
    exdates: Vec<DateTime<Tz>>,
    recurrence_id: Option<DateTime<Tz>>,
    editable: bool,
}

fn sources(dir: &Path) -> Vec<Source> {
    let mut out = Vec::new();
    let Ok(entries) = std::fs::read_dir(dir) else {
        return out;
    };
    for e in entries.flatten() {
        let path = e.path();
        if !path.extension().is_some_and(|x| x.eq_ignore_ascii_case("ics")) {
            continue;
        }
        let Ok(text) = std::fs::read_to_string(&path) else {
            continue;
        };
        let ours = text.contains(PRODID);
        let evs = events_in(&text);
        let editable = ours && evs.len() == 1;
        for ev in evs {
            let Some(start) = ev.get("DTSTART").and_then(parse_when) else {
                continue;
            };
            let end = ev.get("DTEND").and_then(parse_when);
            let duration = match (start, end) {
                (When::Date(a), Some(When::Date(b))) => b - a,
                (When::Time(a), Some(When::Time(b))) => b - a,
                (When::Date(a), Some(When::Time(b))) => b.naive_utc() - a.and_time(NaiveTime::MIN),
                (When::Time(a), Some(When::Date(b))) => b.and_time(NaiveTime::MIN) - a.naive_utc(),
                (_, None) => ev
                    .get("DURATION")
                    .and_then(|p| parse_duration(&p.value))
                    .unwrap_or(match start {
                        When::Date(_) => Duration::days(1),
                        When::Time(_) => Duration::zero(),
                    }),
            };
            let exdates = ev
                .all("EXDATE")
                .flat_map(|p| {
                    p.value
                        .split(',')
                        .filter_map(|v| {
                            parse_when(&Prop {
                                value: v.to_string(),
                                ..p.clone()
                            })
                        })
                        .map(When::as_dt)
                        .collect::<Vec<_>>()
                })
                .collect();
            out.push(Source {
                uid: ev.text("UID"),
                title: ev.text("SUMMARY"),
                location: ev.text("LOCATION"),
                description: ev.text("DESCRIPTION"),
                start,
                duration: duration.max(Duration::zero()),
                rrule: ev.get("RRULE").map(|p| p.value.clone()),
                exdates,
                recurrence_id: ev.get("RECURRENCE-ID").and_then(parse_when).map(When::as_dt),
                editable,
            });
        }
    }
    out
}

/// Occurrences overlapping [from, to) (local dates).
pub fn query(dir: &Path, from: NaiveDate, to: NaiveDate) -> Vec<Value> {
    let srcs = sources(dir);
    let from_dt = local_tz()
        .from_local_datetime(&from.and_time(NaiveTime::MIN))
        .earliest()
        .unwrap_or_else(|| Tz::UTC.from_utc_datetime(&from.and_time(NaiveTime::MIN)));
    let to_dt = local_tz()
        .from_local_datetime(&to.and_time(NaiveTime::MIN))
        .earliest()
        .unwrap_or_else(|| Tz::UTC.from_utc_datetime(&to.and_time(NaiveTime::MIN)));
    // instances replaced by a RECURRENCE-ID override
    let overridden: HashSet<(String, i64)> = srcs
        .iter()
        .filter_map(|s| s.recurrence_id.map(|r| (s.uid.clone(), r.timestamp())))
        .collect();

    let mut out: Vec<(i64, Value)> = Vec::new();
    for s in &srcs {
        let all_day = matches!(s.start, When::Date(_));
        let starts: Vec<DateTime<Tz>> = match (&s.rrule, s.recurrence_id) {
            (Some(rule), None) => {
                let Ok(r) = rule.parse::<RRule<Unvalidated>>() else {
                    continue;
                };
                let Ok(mut set) = r.build(s.start.as_dt()) else {
                    continue;
                };
                for x in &s.exdates {
                    set = set.exdate(*x);
                }
                // all-day starts are UTC midnights; widen the window a day each side
                let pad = Duration::days(1) + s.duration;
                set.after(from_dt - pad)
                    .before(to_dt + Duration::days(1))
                    .all(1000)
                    .dates
                    .into_iter()
                    .filter(|d| !overridden.contains(&(s.uid.clone(), d.timestamp())))
                    .collect()
            }
            _ => vec![s.start.as_dt()],
        };
        for st in starts {
            let en = st + s.duration;
            let (start, end, key) = if all_day {
                let d0 = st.naive_utc().date();
                let d1 = en.naive_utc().date().max(d0 + Duration::days(1));
                if d1 <= from || d0 >= to {
                    continue;
                }
                let key = local_tz()
                    .from_local_datetime(&d0.and_time(NaiveTime::MIN))
                    .earliest()
                    .map(|t| t.timestamp())
                    .unwrap_or(0);
                (d0.to_string(), d1.to_string(), key)
            } else {
                // zero-length events still show on their day
                if en < from_dt || st >= to_dt || (en == from_dt && s.duration > Duration::zero()) {
                    continue;
                }
                (fmt_local(st), fmt_local(en), st.timestamp())
            };
            out.push((
                key,
                json!({
                    "uid": s.uid, "title": s.title, "location": s.location,
                    "description": s.description, "start": start, "end": end,
                    "all_day": all_day, "recurring": s.rrule.is_some(), "editable": s.editable,
                }),
            ));
        }
    }
    out.sort_by_key(|(k, v)| (*k, !v["all_day"].as_bool().unwrap_or(false)));
    out.into_iter().map(|(_, v)| v).collect()
}

fn own_file(dir: &Path, uid: &str) -> Option<PathBuf> {
    let safe: String = uid
        .chars()
        .map(|c| if c.is_ascii_alphanumeric() || "-_.@".contains(c) { c } else { '_' })
        .collect();
    let p = dir.join(format!("{safe}.ics"));
    let text = std::fs::read_to_string(&p).ok();
    match text {
        Some(t) if !t.contains(PRODID) => None, // someone else's file with that name
        _ => Some(p),
    }
}

fn new_uid() -> String {
    let now = Utc::now();
    format!(
        "{}-{:04x}@grimshell",
        now.format("%Y%m%dT%H%M%S"),
        (now.timestamp_subsec_nanos() ^ std::process::id()) & 0xffff
    )
}

/// Create or replace one of our events. Returns the uid.
pub fn save(dir: &Path, msg: &Value) -> Result<String, String> {
    let title = msg["title"].as_str().unwrap_or("").trim();
    if title.is_empty() {
        return Err("an event needs a title".into());
    }
    let all_day = msg["all_day"].as_bool().unwrap_or(false);
    let parse_dt = |k: &str| -> Result<NaiveDateTime, String> {
        let s = msg[k].as_str().unwrap_or("");
        NaiveDateTime::parse_from_str(s, "%Y-%m-%dT%H:%M")
            .or_else(|_| NaiveDateTime::parse_from_str(s, "%Y-%m-%dT%H:%M:%S"))
            .or_else(|_| NaiveDate::parse_from_str(s, "%Y-%m-%d").map(|d| d.and_time(NaiveTime::MIN)))
            .map_err(|_| format!("bad {k}: {s:?}"))
    };
    let start = parse_dt("start")?;
    let mut end = msg["end"].as_str().map(|_| parse_dt("end")).transpose()?.unwrap_or(start);
    let uid = msg["uid"]
        .as_str()
        .filter(|u| !u.is_empty())
        .map(String::from)
        .unwrap_or_else(new_uid);
    let path = own_file(dir, &uid).ok_or("that event belongs to another calendar file")?;

    let (dtstart, dtend) = if all_day {
        if end.date() <= start.date() {
            end = start + Duration::days(1);
        }
        (
            format!("DTSTART;VALUE=DATE:{}", start.format("%Y%m%d")),
            format!("DTEND;VALUE=DATE:{}", end.format("%Y%m%d")),
        )
    } else {
        if end < start {
            end = start;
        }
        // floating local time: follows you when you travel, fine for a personal calendar
        (
            format!("DTSTART:{}", start.format("%Y%m%dT%H%M%S")),
            format!("DTEND:{}", end.format("%Y%m%dT%H%M%S")),
        )
    };
    let mut lines = vec![
        "BEGIN:VCALENDAR".to_string(),
        "VERSION:2.0".into(),
        format!("PRODID:{PRODID}"),
        "BEGIN:VEVENT".into(),
        format!("UID:{uid}"),
        format!("DTSTAMP:{}", Utc::now().format("%Y%m%dT%H%M%SZ")),
        dtstart,
        dtend,
        format!("SUMMARY:{}", escape(title)),
    ];
    for (key, prop) in [("location", "LOCATION"), ("description", "DESCRIPTION")] {
        if let Some(v) = msg[key].as_str().filter(|v| !v.trim().is_empty()) {
            lines.push(format!("{prop}:{}", escape(v.trim())));
        }
    }
    match msg["repeat"].as_str().unwrap_or("none") {
        "none" | "" => {}
        r @ ("daily" | "weekly" | "monthly" | "yearly") => {
            lines.push(format!("RRULE:FREQ={}", r.to_ascii_uppercase()))
        }
        r => return Err(format!("unknown repeat {r:?}")),
    }
    lines.extend(["END:VEVENT".into(), "END:VCALENDAR".into()]);
    std::fs::create_dir_all(dir).map_err(|e| format!("{}: {e}", dir.display()))?;
    let tmp = path.with_extension("ics.tmp");
    std::fs::write(&tmp, lines.join("\r\n") + "\r\n")
        .and_then(|_| std::fs::rename(&tmp, &path))
        .map_err(|e| format!("{}: {e}", path.display()))?;
    Ok(uid)
}

pub fn delete(dir: &Path, uid: &str) -> Result<(), String> {
    let path = own_file(dir, uid).ok_or("that event belongs to another calendar file")?;
    if !path.exists() {
        return Err(format!("no event {uid}"));
    }
    std::fs::remove_file(&path).map_err(|e| format!("{}: {e}", path.display()))
}

/// Current UTC offsets of IANA zones (DST-aware), for world clocks.
pub fn zones(names: &[String]) -> Vec<Value> {
    let now = Utc::now();
    names
        .iter()
        .map(|z| match z.parse::<chrono_tz::Tz>() {
            Ok(tz) => json!({
                "zone": z,
                "name": z.rsplit('/').next().unwrap_or(z).replace('_', " "),
                "offset": now.with_timezone(&tz).offset().fix().local_minus_utc(),
            }),
            Err(_) => json!({ "zone": z, "name": z, "offset": null, "error": "unknown time zone" }),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tmpdir(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("grimshell-cal-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&d);
        std::fs::create_dir_all(&d).unwrap();
        d
    }
    fn d(s: &str) -> NaiveDate {
        NaiveDate::parse_from_str(s, "%Y-%m-%d").unwrap()
    }

    #[test]
    fn durations() {
        assert_eq!(parse_duration("PT1H30M"), Some(Duration::minutes(90)));
        assert_eq!(parse_duration("P2W"), Some(Duration::weeks(2)));
        assert_eq!(parse_duration("-PT15M"), Some(Duration::minutes(-15)));
    }

    #[test]
    fn foreign_file_with_recurrence_and_folding() {
        let dir = tmpdir("foreign");
        std::fs::write(
            dir.join("x.ics"),
            "BEGIN:VCALENDAR\r\nPRODID:-//Other//EN\r\nBEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Stand\r\n  up\\, daily\r\n\
             DTSTART;TZID=Europe/Madrid:20261201T090000\r\nDURATION:PT15M\r\nRRULE:FREQ=DAILY;COUNT=5\r\n\
             EXDATE;TZID=Europe/Madrid:20261203T090000\r\nBEGIN:VALARM\r\nSUMMARY:nope\r\nEND:VALARM\r\nEND:VEVENT\r\n\
             BEGIN:VEVENT\r\nUID:b\r\nSUMMARY:Holiday\r\nDTSTART;VALUE=DATE:20261224\r\nDTEND;VALUE=DATE:20261226\r\nEND:VEVENT\r\n\
             END:VCALENDAR\r\n",
        )
        .unwrap();
        let ev = query(&dir, d("2026-12-01"), d("2027-01-01"));
        let stand: Vec<_> = ev.iter().filter(|e| e["uid"] == "a").collect();
        assert_eq!(stand.len(), 4, "5 minus the EXDATE");
        assert_eq!(stand[0]["title"], "Stand up, daily");
        assert_eq!(stand[0]["editable"], false);
        let hol: Vec<_> = ev.iter().filter(|e| e["uid"] == "b").collect();
        assert_eq!(hol[0]["start"], "2026-12-24");
        assert_eq!(hol[0]["end"], "2026-12-26");
        // a window that only overlaps the 2nd day of the holiday
        assert_eq!(query(&dir, d("2026-12-25"), d("2026-12-26")).len(), 1);
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn save_edit_delete() {
        let dir = tmpdir("own");
        let uid = save(
            &dir,
            &json!({"title":"Dentist; 2nd","start":"2026-12-06T16:30","end":"2026-12-06T17:15"}),
        )
        .unwrap();
        let ev = query(&dir, d("2026-12-06"), d("2026-12-07"));
        assert_eq!(ev.len(), 1);
        assert_eq!(ev[0]["title"], "Dentist; 2nd");
        assert_eq!(ev[0]["start"], "2026-12-06T16:30:00");
        assert_eq!(ev[0]["editable"], true);
        save(
            &dir,
            &json!({"uid":uid,"title":"Birthday","start":"2026-12-06","all_day":true,"repeat":"yearly"}),
        )
        .unwrap();
        let ev = query(&dir, d("2027-12-01"), d("2027-12-31"));
        assert_eq!(ev.len(), 1);
        assert_eq!(ev[0]["start"], "2027-12-06");
        delete(&dir, &uid).unwrap();
        assert!(query(&dir, d("2026-01-01"), d("2028-01-01")).is_empty());
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn zone_offsets() {
        let z = zones(&["UTC".into(), "Asia/Tokyo".into(), "Nope/Nope".into()]);
        assert_eq!(z[0]["offset"], 0);
        assert_eq!(z[1]["offset"], 9 * 3600);
        assert_eq!(z[1]["name"], "Tokyo");
        assert!(z[2]["offset"].is_null());
    }
}
