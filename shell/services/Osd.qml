pragma Singleton

import QtQuick
import Quickshell

// On-screen indicator state: which value to show ("volume" | "mic" |
// "brightness") and whether it's up. Volume changes from anywhere (keys,
// pavucontrol, IPC) show it; brightness/mic show it through their IPC calls.
// Lua: osd = { enabled = true, position = "bottom", timeout = 1500 }
Singleton {
    id: root

    readonly property var cfg: Config.data.osd ?? ({})
    readonly property bool enabled: cfg.enabled ?? true
    property string kind: "volume"
    property bool showing: false

    function show(k: string) {
        if (!enabled || Shell.open === "controlcenter")
            return;
        kind = k;
        showing = true;
        hide.restart();
    }

    Timer {
        id: hide
        interval: root.cfg.timeout ?? 1500
        onTriggered: root.showing = false
    }

    // Ignore the initial values (and the jump when the default device changes).
    property bool armed: false
    Timer {
        id: arm
        interval: 1500
        running: true
        onTriggered: root.armed = true
    }
    Connections {
        target: Audio
        function onVolumeChanged() {
            if (root.armed)
                root.show("volume");
        }
        function onMutedChanged() {
            if (root.armed)
                root.show("volume");
        }
        function onSinkChanged() {
            root.armed = false;
            arm.restart();
        }
    }
}
