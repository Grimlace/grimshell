//! vptr — a long-lived wlr virtual pointer for dev/headless.
//!
//! Tools like wlrctl create a pointer per command and drop it right away;
//! nested compositors then miss button events (they bind wl_pointer too
//! late). This keeps one device alive and reads commands from stdin:
//!
//!   move <x> <y>             absolute position in output pixels
//!   down|up|click <button>   left | right | middle
//!   scroll <steps>           wheel notches, negative = up
//!
//! usage: vptr <width> <height>
use std::io::BufRead;
use std::time::Instant;
use wayland_client::globals::{GlobalListContents, registry_queue_init};
use wayland_client::protocol::wl_pointer::{Axis, AxisSource, ButtonState};
use wayland_client::protocol::{wl_registry, wl_seat::WlSeat};
use wayland_client::{Connection, Dispatch, QueueHandle, delegate_noop};
use wayland_protocols_wlr::virtual_pointer::v1::client::{
    zwlr_virtual_pointer_manager_v1::ZwlrVirtualPointerManagerV1,
    zwlr_virtual_pointer_v1::ZwlrVirtualPointerV1,
};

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

fn button_code(name: &str) -> u32 {
    match name {
        "right" => 0x111,
        "middle" => 0x112,
        _ => 0x110,
    }
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<u32> = std::env::args().skip(1).filter_map(|a| a.parse().ok()).collect();
    let (w, h) = (*args.first().unwrap_or(&1920), *args.get(1).unwrap_or(&1080));

    let conn = Connection::connect_to_env()?;
    let (globals, mut queue) = registry_queue_init::<State>(&conn)?;
    let qh = queue.handle();
    let seat: WlSeat = globals.bind(&qh, 1..=7, ())?;
    let mgr: ZwlrVirtualPointerManagerV1 = globals.bind(&qh, 1..=2, ())?;
    let ptr = mgr.create_virtual_pointer(Some(&seat), &qh, ());
    queue.roundtrip(&mut State)?;

    let start = Instant::now();
    let now = || start.elapsed().as_millis() as u32;
    for line in std::io::stdin().lock().lines() {
        let line = line?;
        let f: Vec<&str> = line.split_whitespace().collect();
        match f.as_slice() {
            ["move", x, y] => {
                let (x, y): (u32, u32) = (x.parse()?, y.parse()?);
                ptr.motion_absolute(now(), x.min(w - 1), y.min(h - 1), w, h);
            }
            ["down", b] => ptr.button(now(), button_code(b), ButtonState::Pressed),
            ["up", b] => ptr.button(now(), button_code(b), ButtonState::Released),
            ["click", b] => {
                ptr.button(now(), button_code(b), ButtonState::Pressed);
                ptr.frame();
                ptr.button(now(), button_code(b), ButtonState::Released);
            }
            ["scroll", n] => {
                let n: i32 = n.parse()?;
                ptr.axis_source(AxisSource::Wheel);
                ptr.axis_discrete(now(), Axis::VerticalScroll, 15.0 * n as f64, n);
            }
            [] => continue,
            _ => eprintln!("vptr: unknown command: {line}"),
        }
        ptr.frame();
        queue.roundtrip(&mut State)?;
    }
    Ok(())
}
