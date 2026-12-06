//! vinput — a long-lived virtual pointer + keyboard for dev/headless.
//!
//! One-shot tools (wlrctl, wtype) create a device per command and drop it;
//! nested compositors then miss events (they bind wl_pointer/wl_keyboard too
//! late), and wtype's per-string keymaps don't survive niri, which reads raw
//! keycodes with its own layout. This keeps one pointer and one keyboard with
//! a standard US keymap alive and reads commands from stdin:
//!
//!   move <x> <y>             absolute position in output pixels
//!   down|up|click <button>   left | right | middle
//!   scroll <steps>           wheel notches, negative = up
//!   key <combo>…             e.g. `key Escape`, `key shift+Tab`, `key ctrl+a Down Down`
//!   type <text…>             types text (US layout)
//!
//! usage: vinput <width> <height>
use std::io::{BufRead, Write};
use std::os::fd::AsFd;
use std::time::Instant;
use wayland_client::globals::{GlobalListContents, registry_queue_init};
use wayland_client::protocol::wl_keyboard::KeymapFormat;
use wayland_client::protocol::wl_pointer::{Axis, AxisSource, ButtonState};
use wayland_client::protocol::{wl_registry, wl_seat::WlSeat};
use wayland_client::{Connection, Dispatch, QueueHandle, delegate_noop};
use wayland_protocols_misc::zwp_virtual_keyboard_v1::client::{
    zwp_virtual_keyboard_manager_v1::ZwpVirtualKeyboardManagerV1,
    zwp_virtual_keyboard_v1::ZwpVirtualKeyboardV1,
};
use wayland_protocols_wlr::virtual_pointer::v1::client::{
    zwlr_virtual_pointer_manager_v1::ZwlrVirtualPointerManagerV1,
    zwlr_virtual_pointer_v1::ZwlrVirtualPointerV1,
};

const KEYMAP: &str = include_str!("../keymap-us.xkb");

struct State;

impl Dispatch<wl_registry::WlRegistry, GlobalListContents> for State {
    fn event(
        _: &mut Self,
        _: &wl_registry::WlRegistry,
        _: wl_registry::Event,
        _: &GlobalListContents,
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
    }
}
delegate_noop!(State: ignore WlSeat);
delegate_noop!(State: ZwlrVirtualPointerManagerV1);
delegate_noop!(State: ZwlrVirtualPointerV1);
delegate_noop!(State: ZwpVirtualKeyboardManagerV1);
delegate_noop!(State: ZwpVirtualKeyboardV1);

fn button_code(name: &str) -> u32 {
    match name {
        "right" => 0x111,
        "middle" => 0x112,
        _ => 0x110,
    }
}

// modifier masks of the standard keymap
const SHIFT: u32 = 1;
const CTRL: u32 = 4;
const ALT: u32 = 8;
const SUPER: u32 = 64;

/// evdev code of a named key
fn named_key(name: &str) -> Option<u32> {
    Some(match name.to_ascii_lowercase().as_str() {
        "escape" | "esc" => 1,
        "backspace" => 14,
        "tab" => 15,
        "return" | "enter" => 28,
        "space" => 57,
        "left" => 105,
        "right" => 106,
        "up" => 103,
        "down" => 108,
        "home" => 102,
        "end" => 107,
        "pageup" => 104,
        "pagedown" => 109,
        "delete" => 111,
        "f1" => 59,
        "f2" => 60,
        "f3" => 61,
        "f4" => 62,
        "f5" => 63,
        _ => {
            let mut chars = name.chars();
            let (Some(c), None) = (chars.next(), chars.next()) else {
                return None;
            };
            return char_key(c).map(|(code, _)| code);
        }
    })
}

/// evdev code + whether shift is needed, for a character on a US layout
fn char_key(c: char) -> Option<(u32, bool)> {
    const LOWER: &str = "`1234567890-=qwertyuiop[]\\asdfghjkl;'zxcvbnm,./ ";
    const UPPER: &str = "~!@#$%^&*()_+QWERTYUIOP{}|ASDFGHJKL:\"ZXCVBNM<>? ";
    const CODES: [u32; 48] = [
        41, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, // ` 1..0 - =
        16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 43, // q..p [ ] \
        30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, // a..l ; '
        44, 45, 46, 47, 48, 49, 50, 51, 52, 53, // z..m , . /
        57, // space
    ];
    if let Some(i) = LOWER.chars().position(|x| x == c) {
        return Some((CODES[i], false));
    }
    UPPER.chars().position(|x| x == c).map(|i| (CODES[i], c != ' '))
}

struct Kb<'a> {
    kb: &'a ZwpVirtualKeyboardV1,
    start: Instant,
}

impl Kb<'_> {
    fn now(&self) -> u32 {
        self.start.elapsed().as_millis() as u32
    }
    fn mods(&self, mask: u32) {
        self.kb.modifiers(mask, 0, 0, 0);
    }
    /// press `code` with modifier mask held (modifier keys are pressed too)
    fn tap(&self, code: u32, mask: u32) {
        let mod_keys: Vec<u32> = [(SHIFT, 42), (CTRL, 29), (ALT, 56), (SUPER, 125)]
            .iter()
            .filter(|(m, _)| mask & m != 0)
            .map(|(_, k)| *k)
            .collect();
        for k in &mod_keys {
            self.kb.key(self.now(), *k, 1);
        }
        self.mods(mask);
        self.kb.key(self.now(), code, 1);
        self.kb.key(self.now(), code, 0);
        for k in mod_keys.iter().rev() {
            self.kb.key(self.now(), *k, 0);
        }
        self.mods(0);
    }
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<u32> = std::env::args().skip(1).filter_map(|a| a.parse().ok()).collect();
    let (w, h) = (*args.first().unwrap_or(&1920), *args.get(1).unwrap_or(&1080));

    let conn = Connection::connect_to_env()?;
    let (globals, mut queue) = registry_queue_init::<State>(&conn)?;
    let qh = queue.handle();
    let seat: WlSeat = globals.bind(&qh, 1..=7, ())?;
    let pmgr: ZwlrVirtualPointerManagerV1 = globals.bind(&qh, 1..=2, ())?;
    let kmgr: ZwpVirtualKeyboardManagerV1 = globals.bind(&qh, 1..=1, ())?;
    let ptr = pmgr.create_virtual_pointer(Some(&seat), &qh, ());
    let kb = kmgr.create_virtual_keyboard(&seat, &qh, ());

    // keymap goes over a file descriptor (NUL-terminated)
    let dir = std::env::var_os("XDG_RUNTIME_DIR").unwrap_or_else(|| "/tmp".into());
    let path = std::path::Path::new(&dir).join(format!("vinput-keymap-{}", std::process::id()));
    std::fs::File::create(&path)?.write_all(format!("{KEYMAP}\0").as_bytes())?;
    let keymap = std::fs::File::open(&path)?;
    kb.keymap(KeymapFormat::XkbV1.into(), keymap.as_fd(), KEYMAP.len() as u32 + 1);
    queue.roundtrip(&mut State)?;
    let _ = std::fs::remove_file(&path);

    let start = Instant::now();
    let now = || start.elapsed().as_millis() as u32;
    let keys = Kb { kb: &kb, start };
    for line in std::io::stdin().lock().lines() {
        let line = line?;
        let (cmd, rest) = line.trim().split_once(' ').unwrap_or((line.trim(), ""));
        match cmd {
            "move" => {
                let mut it = rest.split_whitespace().map(|v| v.parse::<u32>());
                if let (Some(Ok(x)), Some(Ok(y))) = (it.next(), it.next()) {
                    ptr.motion_absolute(now(), x.min(w - 1), y.min(h - 1), w, h);
                    ptr.frame();
                }
            }
            "down" | "up" => {
                let state = if cmd == "down" { ButtonState::Pressed } else { ButtonState::Released };
                ptr.button(now(), button_code(rest), state);
                ptr.frame();
            }
            "click" => {
                ptr.button(now(), button_code(rest), ButtonState::Pressed);
                ptr.frame();
                ptr.button(now(), button_code(rest), ButtonState::Released);
                ptr.frame();
            }
            "scroll" => {
                let n: i32 = rest.trim().parse().unwrap_or(1);
                ptr.axis_source(AxisSource::Wheel);
                ptr.axis_discrete(now(), Axis::VerticalScroll, 15.0 * n as f64, n);
                ptr.frame();
            }
            "key" => {
                for combo in rest.split_whitespace() {
                    let mut mask = 0;
                    let mut code = None;
                    for part in combo.split('+') {
                        match part.to_ascii_lowercase().as_str() {
                            "shift" => mask |= SHIFT,
                            "ctrl" | "control" => mask |= CTRL,
                            "alt" => mask |= ALT,
                            "super" | "logo" => mask |= SUPER,
                            _ => code = named_key(part),
                        }
                    }
                    match code {
                        Some(c) => keys.tap(c, mask),
                        None => eprintln!("vinput: unknown key: {combo}"),
                    }
                }
            }
            "type" => {
                for c in rest.chars() {
                    match char_key(c) {
                        Some((code, shift)) => keys.tap(code, if shift { SHIFT } else { 0 }),
                        None => eprintln!("vinput: can't type {c:?}"),
                    }
                }
            }
            "" => continue,
            _ => eprintln!("vinput: unknown command: {line}"),
        }
        queue.roundtrip(&mut State)?;
    }
    Ok(())
}
