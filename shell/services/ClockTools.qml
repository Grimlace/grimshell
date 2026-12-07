pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Stopwatch, timer and world clocks for the dashboard's Clock tab. They live
// here (not in the page) so they keep running while the dashboard is closed.
// Lua: dashboard = { clock = { zones = { "UTC", "Europe/Madrid", … }, timers = { 1, 5, 25 } } }
// IPC: grimshell ipc timer start <minutes> | pause | reset | get
Singleton {
    id: root

    readonly property var cfg: Config.data.dashboard?.clock ?? ({})
    // Locale for day / month names: clock.locale, else your language (LANG /
    // LC_MESSAGES), not LC_TIME — so an English desktop with Colombian date
    // formats still says "Sunday".
    readonly property string locale: {
        if (Config.clock.locale)
            return Config.clock.locale;
        const env = Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || "";
        const l = env.split(".")[0].split("@")[0];
        return l === "C" || l === "POSIX" ? "en_US" : l;
    }
    readonly property var presets: cfg.timers ?? [1, 5, 25] // minutes

    // a ticking clock for everything below (precise while something runs)
    property date now: new Date()
    Timer {
        interval: root.swRunning || root.tmRunning ? 50 : 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    // ---------------------------------------------------------------- stopwatch
    property bool swRunning: false
    property real swBase: 0      // ms accumulated before the current run
    property real swStarted: 0   // epoch ms of the current run
    readonly property real swElapsed: swBase + (swRunning ? now.getTime() - swStarted : 0)
    property var laps: []
    function swToggle() {
        if (swRunning) {
            swBase += Date.now() - swStarted;
            swRunning = false;
        } else {
            swStarted = Date.now();
            swRunning = true;
        }
        now = new Date();
    }
    function swLap() {
        if (swRunning || swBase > 0)
            laps = [swElapsed].concat(laps).slice(0, 20);
    }
    function swReset() {
        swRunning = false;
        swBase = 0;
        laps = [];
    }

    // ---------------------------------------------------------------- timer
    property real tmDuration: (presets[1] ?? presets[0] ?? 5) * 60000
    property bool tmRunning: false
    property real tmLeftBase: tmDuration // ms left when last paused
    property real tmStarted: 0
    readonly property real tmLeft: Math.max(0, tmLeftBase - (tmRunning ? now.getTime() - tmStarted : 0))
    readonly property bool tmActive: tmRunning || tmLeftBase < tmDuration
    function tmSet(minutes: real) {
        tmDuration = minutes * 60000;
        tmRunning = false;
        tmLeftBase = tmDuration;
    }
    function tmToggle() {
        if (tmRunning) {
            tmLeftBase = tmLeft;
            tmRunning = false;
        } else {
            if (tmLeftBase <= 0)
                tmLeftBase = tmDuration;
            tmStarted = Date.now();
            tmRunning = true;
        }
        now = new Date();
    }
    function tmReset() {
        tmRunning = false;
        tmLeftBase = tmDuration;
    }
    onTmLeftChanged: if (tmRunning && tmLeft <= 0) {
        tmRunning = false;
        tmLeftBase = 0;
        Quickshell.execDetached(["notify-send", "-a", "grimshell", "-i", "alarm", "Timer done", root.fmt(tmDuration, false) + " is up"]);
        Config.emit("timer_done", { duration: tmDuration / 1000 });
    }

    // 83500 -> "01:23.5" (tenths) or "01:23"; hours when needed
    function fmt(ms: real, tenths: bool): string {
        const p = n => String(n).padStart(2, "0");
        const total = Math.floor(ms / 1000);
        const h = Math.floor(total / 3600), m = Math.floor(total / 60) % 60, s = total % 60;
        const base = (h > 0 ? `${h}:${p(m)}` : p(m)) + `:${p(s)}`;
        return tenths ? `${base}.${Math.floor(ms / 100) % 10}` : base;
    }

    // ---------------------------------------------------------------- world clocks
    readonly property var zoneNames: cfg.zones ?? ["UTC", "America/New_York", "Europe/Madrid", "Asia/Tokyo"]
    property var zones: [] // { zone, name, offset (s east of UTC) }
    property int zonesId: 0
    function refreshZones() {
        zonesId++;
        Config.send({ type: "zones", id: zonesId, zones: zoneNames });
    }
    onZoneNamesChanged: refreshZones()
    Component.onCompleted: refreshZones()
    // offsets change with DST; refresh hourly
    Timer {
        interval: 3600000
        running: true
        repeat: true
        onTriggered: root.refreshZones()
    }
    Connections {
        target: Config
        function onZonesResults(msg) {
            if (msg.id === root.zonesId)
                root.zones = (msg.zones ?? []).filter(z => z.offset !== null);
        }
        function onReadyChanged() {
            root.refreshZones();
        }
    }
    // a Date whose *local* fields show the time in that zone
    function inZone(offset: int, at: date): date {
        return new Date(at.getTime() + offset * 1000 + at.getTimezoneOffset() * 60000);
    }
    // "+6 h", "−5:30 h · yesterday", "same time"
    function zoneDiff(offset: int, at: date): string {
        const diff = offset + at.getTimezoneOffset() * 60; // seconds vs local
        let s = "same time";
        if (diff !== 0) {
            const a = Math.abs(diff), h = Math.floor(a / 3600), m = Math.round(a % 3600 / 60);
            s = `${diff > 0 ? "+" : "−"}${h}${m ? ":" + String(m).padStart(2, "0") : ""} h`;
        }
        const z = inZone(offset, at);
        const dz = new Date(z.getFullYear(), z.getMonth(), z.getDate()), dl = new Date(at.getFullYear(), at.getMonth(), at.getDate());
        const days = Math.round((dz - dl) / 86400000);
        return days === 0 ? s : `${s} · ${days > 0 ? "tomorrow" : "yesterday"}`;
    }

    IpcHandler {
        target: "timer"

        function start(minutes: real): void {
            root.tmSet(minutes);
            root.tmToggle();
        }
        function pause(): void {
            if (root.tmRunning)
                root.tmToggle();
        }
        function reset(): void {
            root.tmReset();
        }
        function get(): string {
            return root.tmActive ? `${root.tmRunning ? "running" : "paused"} ${root.fmt(root.tmLeft, false)}` : "idle";
        }
    }
}
