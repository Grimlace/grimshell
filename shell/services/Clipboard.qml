pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history, kept by cliphist (github.com/sentriz/cliphist).
// With clipboard.watch = true (default) the shell runs
// `wl-paste --watch cliphist store` itself, so everything you copy is kept;
// set it to false if you already start that from niri.
// Lua: clipboard = { enabled, watch, max_items }
// IPC: grimshell ipc clipboard toggle | clear
Singleton {
    id: root

    readonly property var cfg: Config.data.clipboard ?? ({})
    readonly property bool enabled: cfg.enabled !== false
    readonly property string cache: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/grimshell/clipboard"

    // [{ id, text, image: "png" | "" }] newest first
    property var entries: []
    property string error: ""

    function refresh() {
        if (!lister.running)
            lister.running = true;
    }
    function copy(e) {
        Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", e.id]);
    }
    function remove(e) {
        entries = entries.filter(x => x.id !== e.id);
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist delete', "sh", e.id]);
    }
    function clear() {
        entries = [];
        Quickshell.execDetached(["cliphist", "wipe"]);
    }
    // a decoded image on disk (made once, on demand)
    function imagePath(e): string {
        return `${cache}/${e.id}.${e.image}`;
    }
    function decodeImage(e) {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$2")" && [ -s "$2" ] || cliphist decode "$1" > "$2"', "sh", e.id, imagePath(e)]);
    }

    // keep the history
    Process {
        running: root.enabled && root.cfg.watch !== false
        command: ["wl-paste", "--watch", "cliphist", "store"]
        onExited: code => {
            if (code !== 0)
                root.error = "wl-paste --watch stopped (are wl-clipboard and cliphist installed?)";
        }
    }

    Process {
        id: lister
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const max = root.cfg.max_items ?? 200;
                const out = [];
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t");
                    if (tab < 0)
                        continue;
                    const id = line.slice(0, tab), body = line.slice(tab + 1);
                    // "[[ binary data 12 KiB png 300x200 ]]"
                    const m = body.match(/^\[\[ binary data .* (png|jpe?g|webp|bmp|gif)/i);
                    out.push({ id, text: m ? body.replace(/^\[\[ binary data |\s*\]\]$/g, "") : body, image: m ? m[1].toLowerCase() : "" });
                    if (out.length >= max)
                        break;
                }
                root.entries = out;
                root.error = "";
            }
        }
        onExited: code => {
            if (code !== 0)
                root.error = "cliphist isn't installed";
        }
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            Shell.toggle("clipboard");
        }
        function clear(): void {
            root.clear();
        }
    }
}
