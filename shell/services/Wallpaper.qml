pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

// Wallpaper state. The choice lives in state.json, so it survives restarts:
//   wallpaper          path used on every monitor (matugen follows this one)
//   wallpaper_outputs  { "<output>": path } per-monitor overrides
//   wallpaper_dir      folder chosen with "Change" (else wallpaper.dir)
//   wallpaper_fit      fill | fit | center | stretch (else wallpaper.fit)
// Lua: wallpaper = { enabled, dir, fit, transition, folder_picker, outputs = { ["DP-1"] = path } }
// IPC: grimshell ipc wallpaper set <path> | setOn <output> <path> | getOn <output> | next | prev | random | get | change
Singleton {
    id: root

    readonly property var cfg: Config.data.wallpaper ?? ({})
    readonly property bool enabled: cfg.enabled ?? true
    readonly property string home: Quickshell.env("HOME") ?? ""
    function expand(p: string): string {
        return p.startsWith("~/") ? home + p.slice(1) : p === "~" ? home : p;
    }

    readonly property string dir: expand(Config.state.wallpaper_dir ?? cfg.dir ?? "~/Pictures/Wallpapers")
    readonly property string current: Config.state.wallpaper ?? ""
    readonly property var outputs: Config.state.wallpaper_outputs ?? ({})
    readonly property string fit: Config.state.wallpaper_fit ?? cfg.fit ?? "fill"
    readonly property int transition: cfg.transition ?? 600
    readonly property var fits: ["fill", "fit", "center", "stretch"]

    // images in the folder, sorted by name
    property var images: []
    readonly property bool loading: folder.status === FolderListModel.Loading
    readonly property bool folderExists: folder.status === FolderListModel.Ready || folder.count > 0

    // wallpaper.outputs in the config: fixed per-monitor wallpapers
    readonly property var cfgOutputs: cfg.outputs ?? ({})
    function pathFor(screenName: string): string {
        const c = cfgOutputs[screenName];
        return outputs[screenName] ?? (c ? expand(c) : current);
    }
    // does this monitor have its own wallpaper?
    function hasOwn(screenName: string): bool {
        return outputs[screenName] !== undefined || cfgOutputs[screenName] !== undefined;
    }
    // back to the shared one (a wallpaper.outputs entry still applies)
    function clearFor(screenName: string) {
        const o = Object.assign({}, outputs);
        delete o[screenName];
        Config.setState("wallpaper_outputs", Object.keys(o).length > 0 ? o : null);
    }
    // everywhere (clears per-monitor overrides)
    function set(path: string) {
        if (Object.keys(outputs).length > 0)
            Config.setState("wallpaper_outputs", null);
        Config.setState("wallpaper", path);
    }
    function setFor(screenName: string, path: string) {
        Config.setState("wallpaper_outputs", Object.assign({}, outputs, { [screenName]: path }));
    }
    function setFit(f: string) {
        if (fits.includes(f))
            Config.setState("wallpaper_fit", f);
    }
    function step(n: int) {
        if (images.length === 0)
            return;
        const i = images.indexOf(current);
        set(images[((i < 0 ? (n > 0 ? -1 : 0) : i) + n + images.length) % images.length]);
    }
    function random() {
        if (images.length > 1) {
            let p;
            do
                p = images[Math.floor(Math.random() * images.length)];
            while (p === current);
            set(p);
        } else if (images.length === 1) {
            set(images[0]);
        }
    }

    // "Change": a folder dialog (wallpaper.folder_picker, zenity by default)
    signal folderPicked
    property bool picking: picker.running
    function changeFolder() {
        if (picker.running)
            return;
        const argv = cfg.folder_picker ?? ["zenity", "--file-selection", "--directory", "--title=Wallpaper folder"];
        picker.command = argv.concat(argv[0] === "zenity" ? [`--filename=${dir}/`] : []);
        picker.running = true;
    }
    Process {
        id: picker
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p !== "") {
                    Config.setState("wallpaper_dir", p.replace(/\/$/, ""));
                    root.folderPicked();
                }
            }
        }
    }

    FolderListModel {
        id: folder
        folder: root.dir ? "file://" + root.dir : ""
        showDirs: false
        showHidden: false
        caseSensitive: false
        sortField: FolderListModel.Name
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp", "*.gif", "*.avif", "*.jxl", "*.tif", "*.tiff"]
        onCountChanged: root.collect()
        onStatusChanged: root.collect()
    }
    function collect() {
        const out = [];
        for (let i = 0; i < folder.count; i++)
            out.push(folder.get(i, "filePath"));
        images = out;
    }

    IpcHandler {
        target: "wallpaper"

        function set(path: string): void {
            root.set(root.expand(path));
        }
        function next(): void {
            root.step(1);
        }
        function prev(): void {
            root.step(-1);
        }
        function random(): void {
            root.random();
        }
        function get(): string {
            return root.current;
        }
        // one monitor only: grimshell ipc wallpaper setOn DP-1 ~/a.jpg
        function setOn(output: string, path: string): void {
            root.setFor(output, root.expand(path));
        }
        function getOn(output: string): string {
            return root.pathFor(output);
        }
        function change(): void {
            root.changeFolder();
        }
    }
}
