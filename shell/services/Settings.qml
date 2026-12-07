pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The settings GUI's model. Values shown are the live config (Config.data);
// a change is shown at once (pending) and written to settings.lua a moment
// later by the daemon (grimshell/src/settings.rs), which edits just that value
// and keeps your comments. The file watcher then reloads the config.
//
// IPC: grimshell ipc settings open [page] | toggle | close
Singleton {
    id: root

    property bool open: false
    property string page: "theme"
    property var defaults: ({})
    property var user: ({})     // what settings.lua itself sets
    property var themes: []     // palette names
    property string file: ""
    property string initFile: ""
    property var pending: ({})  // "a.b" -> value not in the config yet
    property var unsent: ({})   // "a.b" -> value still to write
    property string error: ""

    function show(p: string) {
        if (p)
            page = p;
        open = true;
        refresh();
    }
    function refresh() {
        Config.send({ type: "settings_read" });
    }

    function dig(obj, path: string): var {
        let o = obj;
        for (const k of path.split(".")) {
            if (o === null || o === undefined || typeof o !== "object")
                return undefined;
            o = o[k];
        }
        return o;
    }
    // current value: what you just set, else the live config, else the default
    function value(path: string): var {
        if (path in pending)
            return pending[path] ?? dig(defaults, path);
        const v = dig(Config.data, path);
        return v !== undefined ? v : dig(defaults, path);
    }
    function defaultOf(path: string): var {
        return dig(defaults, path);
    }
    function isSet(path: string): bool {
        return dig(user, path) !== undefined;
    }
    function isLocked(path: string): bool {
        return Config.isLocked(path);
    }

    function set(path: string, v) {
        pending = Object.assign({}, pending, { [path]: v });
        unsent = Object.assign({}, unsent, { [path]: v });
        flush.restart();
    }
    // back to the built-in default (removes it from settings.lua)
    function reset(path: string) {
        set(path, null);
    }
    Timer {
        id: flush
        interval: 150
        onTriggered: {
            for (const p in root.unsent)
                Config.send({ type: "settings_set", path: p.split("."), value: root.unsent[p] });
            root.unsent = {};
        }
    }

    Connections {
        target: Config
        function onSettingsData(msg) {
            root.defaults = msg.defaults ?? {};
            root.user = msg.user ?? {};
            root.themes = msg.themes ?? [];
            root.file = msg.file ?? "";
            root.initFile = msg.init ?? "";
            root.error = "";
        }
        // the config caught up: drop pending values it now has
        function onDataChanged() {
            if (Object.keys(root.unsent).length > 0)
                return;
            root.pending = {};
        }
        function onErrorChanged() {
            if (Config.error?.stage === "settings_gui")
                root.error = Config.error.message;
        }
    }

    IpcHandler {
        target: "settings"

        function open(page: string): void {
            root.show(page);
        }
        function toggle(): void {
            if (root.open)
                root.open = false;
            else
                root.show("");
        }
        function close(): void {
            root.open = false;
        }
    }
}
