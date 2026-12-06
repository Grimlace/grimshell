pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool present: (device?.isLaptopBattery ?? false) && (device?.isPresent ?? false)
    // 0..100 (normalise in case the backend reports 0..1)
    readonly property real percent: {
        const p = device?.percentage ?? 0;
        return p <= 1 ? p * 100 : p;
    }
    readonly property bool charging: present && !UPower.onBattery
    readonly property bool low: present && !charging && percent <= (Config.data.battery?.low ?? 15)

    readonly property string icon: {
        if (charging)
            return "battery_charging_full";
        const bars = Math.round(percent / 100 * 6);
        return bars >= 6 ? "battery_full" : `battery_${Math.max(0, bars)}_bar`;
    }
    readonly property string summary: present ? `${Math.round(percent)}%${charging ? " · charging" : ""}` : "No battery"
}
