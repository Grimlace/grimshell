pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Night light: warmer screen colours while on (gammastep holds the tint;
// niri supports the gamma protocol it uses). The on / off state lives in
// state.json ("night"), so it survives restarts.
// Lua: night_light = { temperature = 4000 } -- kelvin, lower = warmer
Singleton {
    id: root

    readonly property int temperature: Math.max(1000, Math.min(6500, Config.data.night_light?.temperature ?? 4000))
    readonly property bool on: Shell.flag("night")
    property bool available: true

    function toggle() {
        Shell.setFlag("night", !on);
    }

    Process {
        id: tint
        running: root.on && root.available
        command: ["gammastep", "-P", "-O", String(root.temperature)]
        onExited: code => {
            // 127: not installed
            if (code === 127)
                root.available = false;
        }
    }
    // a new temperature while on: start over with it
    onTemperatureChanged: if (tint.running) {
        tint.running = false;
        tint.running = true;
    }
}
