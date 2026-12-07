pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Which panel is open, and on which screen. One panel at a time.
// Panels: "controlcenter", "dashboard", "spotlight", "powermenu", "notifications".
// From niri / scripts:  grimshell ipc shell toggle spotlight
Singleton {
    id: root

    property string open: ""
    property var screen: null
    // tab to show when the dashboard opens next (IPC: dashboard open <tab>)
    property string dashboardTab: ""
    // where the open panel was opened from (a bar button: { x, w, bottom } in
    // screen coordinates), or null for keyboard / IPC. Passed to show() / toggle().
    property var origin: null
    // the tray item whose menu "traymenu" shows
    property var trayItem: null

    function isOpen(name: string, scr): bool {
        return open === name && (scr === undefined || screen === null || scr === screen);
    }
    function show(name: string, scr, from) {
        origin = from ?? null;
        screen = scr ?? Quickshell.screens.find(s => s.name === Niri.focusedWorkspace?.output) ?? Quickshell.screens[0] ?? null;
        open = name;
    }
    function toggle(name: string, scr, from) {
        if (open === name && (scr === undefined || scr === screen))
            close();
        else
            show(name, scr, from);
    }
    function close() {
        open = "";
    }

    // Collapsible sections ("wifi", "sound.apps" …): the user's last choice
    // (state.json) wins over control_center.collapsed in the config.
    function isCollapsed(key: string): bool {
        const s = Config.state.collapsed ?? {};
        if (s[key] !== undefined)
            return s[key];
        return (Config.data.control_center?.collapsed ?? []).includes(key);
    }
    function toggleCollapsed(key: string) {
        Config.setState("collapsed", Object.assign({}, Config.state.collapsed ?? {}, { [key]: !isCollapsed(key) }));
    }

    // Runtime toggles kept in state.json: dnd, awake (idle inhibitor).
    function flag(name: string): bool {
        return Config.state[name] === true;
    }
    function setFlag(name: string, on: bool) {
        Config.setState(name, on);
        Config.emit(name, { on: on });
    }

    IpcHandler {
        target: "dashboard"

        // calendar | clock | media | wallpapers
        function open(tab: string): void {
            root.dashboardTab = tab;
            root.show("dashboard");
        }
        function toggle(tab: string): void {
            if (root.open === "dashboard")
                root.close();
            else
                open(tab);
        }
    }

    IpcHandler {
        target: "shell"

        function toggle(name: string): void {
            root.toggle(name);
        }
        function open(name: string): void {
            root.show(name);
        }
        function close(): void {
            root.close();
        }
    }
}
