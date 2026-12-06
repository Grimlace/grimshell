pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Backlight via brightnessctl. Lua: brightness = { device = nil, step = 0.05, min = 0.01 }
Singleton {
    id: root

    readonly property var cfg: Config.data.brightness ?? ({})
    property bool available: false
    property string device: ""
    property real value: 0 // 0..1
    readonly property real step: cfg.step ?? 0.05
    readonly property real minimum: cfg.min ?? 0.01

    readonly property string icon: value < 0.34 ? "brightness_low" : value < 0.67 ? "brightness_medium" : "brightness_high"

    function refresh() {
        if (!query.running)
            query.running = true;
    }
    function set(v: real) {
        const clamped = Math.max(minimum, Math.min(1, v));
        value = clamped; // optimistic; brightnessctl is fast but async
        pending = Math.round(clamped * 100);
        if (!setter.running)
            setter.startWith(pending);
    }
    function change(direction: int) {
        set(value + direction * step);
    }

    // qs ipc call brightness up | down | set 60 | get
    IpcHandler {
        target: "brightness"

        function up(): void {
            root.change(1);
            Osd.show("brightness");
        }
        function down(): void {
            root.change(-1);
            Osd.show("brightness");
        }
        function set(percent: int): void {
            root.set(percent / 100);
            Osd.show("brightness");
        }
        function get(): string {
            return `${Math.round(root.value * 100)}`;
        }
    }

    // Coalesce drags: only the latest value is applied once the previous write ends.
    property int pending: -1
    Process {
        id: setter
        function startWith(pct) {
            command = ["brightnessctl", "-q"].concat(root.device ? ["-d", root.device] : []).concat(["set", `${pct}%`]);
            root.pending = -1;
            running = true;
        }
        onExited: if (root.pending >= 0)
            startWith(root.pending)
    }

    Process {
        id: query
        // -m: device,class,current,percent,max
        command: ["brightnessctl", "-m", "-c", "backlight"].concat(root.cfg.device ? ["-d", root.cfg.device] : [])
        running: true
        stdout: SplitParser {
            onRead: line => {
                const f = line.split(",");
                if (f.length < 5)
                    return;
                root.device = f[0];
                root.value = Number(f[2]) / Math.max(1, Number(f[4]));
                root.available = true;
            }
        }
        onExited: code => {
            if (code !== 0)
                root.available = false;
        }
    }
}
