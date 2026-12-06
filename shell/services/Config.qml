pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Bridge to grimshell: runs the Lua config and exposes the resulting tree.
// Everything in the shell reads settings from here, e.g. Config.bar.height.
Singleton {
    id: root

    // Full config object from grimshell (settings.lua + init.lua merged over defaults).
    property var data: fallback
    // Dotted paths changed by init.lua (the settings GUI shows these as locked).
    property var locked: []
    // Custom Lua widgets: { id: { interval, clickable, scrollable } }
    property var widgets: ({})
    // Latest render of each Lua widget: { id: { text, icon, color, tooltip, visible } }
    property var widgetData: ({})
    // Event names Lua subscribed to with qs.on(); only these are forwarded.
    property var events: []
    // Resolved colour themes { dark: {name, mode, colors, palette}, light: {…} }
    property var themes: ({})
    // Runtime state (state.json): survives restarts, not part of the config.
    property var state: ({})
    property bool ready: false
    // spotlight file/content results from the daemon (see services/Search.qml)
    signal searchResults(var msg)
    // daemon replies for the calendar, world clocks and the image cache
    signal calendarResults(var msg)
    signal calendarChanged
    signal zonesResults(var msg)
    signal imageReady(var msg)
    signal settingsData(var msg)
    property bool usingFallback: true
    // Last Lua error ({ stage, message }) or null.
    property var error: null

    readonly property var bar: data.bar ?? fallback.bar
    readonly property var theme: data.theme ?? fallback.theme
    readonly property var clock: data.clock ?? fallback.clock
    readonly property var workspaces: data.workspaces ?? fallback.workspaces

    function isLocked(path: string): bool {
        return locked.some(p => p === path || path.startsWith(p + "."));
    }

    function send(msg) {
        if (proc.running)
            proc.write(JSON.stringify(msg) + "\n");
    }

    function reload() {
        send({ type: "reload" });
    }

    // Forward a shell event to Lua hooks (only if init.lua listens for it).
    function emit(name: string, data) {
        if (events.includes(name))
            send({ type: "event", name: name, data: data ?? null });
    }

    // Persist a runtime state value (null removes it).
    function setState(key: string, value) {
        root.state = Object.assign({}, root.state, { [key]: value });
        send({ type: "set_state", key: key, value: value ?? null });
    }

    // Click/scroll on a Lua widget. button: left/middle/right/scroll_up/scroll_down
    function widgetInput(id: string, button: string) {
        send({ type: "input", id: id, button: button });
    }

    // Minimal config used until grimshell answers (or if it cannot start at all).
    readonly property var fallback: ({
            theme: { palette: "catppuccin-mocha", mode: "dark", colors: {}, icons: "mono" },
            bar: { style: "full", items_style: "plain", position: "top", height: 34, margin: 0, radius: 0, padding: 10, spacing: 4, left: [], center: [{ id: "clock" }], right: [] },
            clock: { format: "%d/%m/%Y  %H:%M", tooltip_format: "%A, %d %B %Y" },
            workspaces: { show_empty: true, hover_preview: true }
        })

    function handle(line: string) {
        let msg;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            console.warn("[grimshell] non-JSON output:", line);
            return;
        }
        switch (msg.type) {
        case "config":
            root.data = msg.data.config;
            root.locked = msg.data.locked ?? [];
            root.widgets = msg.data.widgets ?? {};
            root.events = msg.data.events ?? [];
            root.themes = msg.data.themes ?? {};
            root.state = msg.data.state ?? {};
            root.usingFallback = msg.fallback;
            if (!msg.fallback)
                root.error = null;
            root.ready = true;
            break;
        case "state":
            root.state = msg.data;
            break;
        case "search":
            root.searchResults(msg);
            break;
        case "calendar":
            root.calendarResults(msg);
            break;
        case "calendar_changed":
            root.calendarChanged();
            break;
        case "zones":
            root.zonesResults(msg);
            break;
        case "image":
            root.imageReady(msg);
            break;
        case "settings":
            root.settingsData(msg);
            break;
        case "widget":
            root.widgetData = Object.assign({}, root.widgetData, { [msg.id]: msg.data });
            break;
        case "error":
            root.error = { stage: msg.stage, message: msg.message };
            console.warn(`[grimshell] ${msg.stage} error:\n${msg.message}`);
            break;
        case "log":
            console.info(`[lua] ${msg.message}`);
            break;
        }
    }

    // First frame: the last config the daemon saved (themes + state included), read
    // synchronously, so the shell starts with the real settings, colours and
    // wallpaper instead of fallbacks. The daemon's answer replaces it moments later.
    readonly property string cacheDir: Quickshell.env("GRIMSHELL_CACHE_DIR") || ((Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/grimshell")
    FileView {
        id: snapshot
        path: root.cacheDir + "/last-config.json"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        if (ready)
            return;
        try {
            const d = JSON.parse(snapshot.text());
            if (d?.config) {
                root.data = d.config;
                root.locked = d.locked ?? [];
                root.widgets = d.widgets ?? {};
                root.events = d.events ?? [];
                root.themes = d.themes ?? {};
                root.state = d.state ?? {};
                root.usingFallback = false;
            }
        } catch (e) {
            // no snapshot yet (first run) or unreadable: fallbacks until the daemon answers
        }
    }

    Process {
        id: proc
        command: [Quickshell.env("GRIMSHELL_BIN") || "grimshell"]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => root.handle(line)
        }
        stderr: SplitParser {
            onRead: line => console.warn("[grimshell]", line)
        }
        onExited: (code, status) => {
            console.warn(`[grimshell] exited (${code}), restarting`);
            restart.start();
        }
    }

    Timer {
        id: restart
        interval: 1000
        onTriggered: proc.running = true
    }
}
