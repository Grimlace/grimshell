pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property bool discovering: adapter?.discovering ?? false
    readonly property var devices: Bluetooth.devices?.values ?? []
    readonly property var connected: devices.filter(d => d.connected)
    // connected → paired → discovered (named only)
    readonly property var sorted: devices.filter(d => d.connected || d.paired || d.name).slice().sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))

    readonly property string icon: !available || !enabled ? "bluetooth_disabled" : connected.length > 0 ? "bluetooth_connected" : "bluetooth"
    readonly property string summary: !available ? "No adapter" : !enabled ? "Off" : connected.length === 0 ? "On · no devices" : connected.map(d => d.name).join(", ")

    function toggle() {
        if (adapter)
            adapter.enabled = !adapter.enabled;
    }
    function setEnabled(on: bool) {
        if (adapter)
            adapter.enabled = on;
    }
    function setDiscovering(on: bool) {
        if (adapter && adapter.enabled)
            adapter.discovering = on;
    }
    function activate(d) {
        if (d.connected)
            d.disconnect();
        else if (d.paired)
            d.connect();
        else
            d.pair();
    }
    // freedesktop device icon name -> Material Symbol
    function deviceIcon(d): string {
        const i = d?.icon ?? "";
        if (i.includes("headset") || i.includes("headphone"))
            return "headphones";
        if (i.includes("audio"))
            return "speaker";
        if (i.includes("keyboard"))
            return "keyboard";
        if (i.includes("mouse"))
            return "mouse";
        if (i.includes("phone"))
            return "smartphone";
        if (i.includes("computer"))
            return "computer";
        if (i.includes("gaming") || i.includes("joystick"))
            return "sports_esports";
        return "bluetooth";
    }
}
