pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Outputs from niri (`niri msg -j outputs`), refreshed on demand.
Singleton {
    id: root

    // [{ name, make, model, width, height, refresh, scale, x, y, focused }]
    property var outputs: []

    function refresh() {
        if (Niri.available && !proc.running)
            proc.running = true;
    }
    function focus(name: string) {
        Niri.action({ FocusMonitor: { output: name } });
    }

    Process {
        id: proc
        command: ["niri", "msg", "-j", "outputs"]
        stdout: StdioCollector {
            onStreamFinished: {
                let data;
                try {
                    data = JSON.parse(text);
                } catch (e) {
                    return;
                }
                const focused = Niri.focusedWorkspace?.output;
                root.outputs = Object.values(data).filter(o => o.logical).map(o => {
                    const mode = o.modes?.[o.current_mode] ?? {};
                    return {
                        name: o.name,
                        make: o.make,
                        model: o.model,
                        width: mode.width ?? o.logical.width,
                        height: mode.height ?? o.logical.height,
                        refresh: (mode.refresh_rate ?? 0) / 1000,
                        scale: o.logical.scale,
                        x: o.logical.x,
                        y: o.logical.y,
                        focused: o.name === focused
                    };
                }).sort((a, b) => a.x - b.x || a.y - b.y);
            }
        }
    }
}
