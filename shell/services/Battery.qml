pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Battery state, low-battery alerts and plug / unplug sounds.
// Lua: battery = {
//   low = 15,          -- the bar icon turns red
//   alerts = true,     -- the notifications below
//   warn = 20,         -- a normal notification
//   critical = 15,     -- one that stays until you close it (×)
//   urgent = 10,       -- another one, only if you closed the critical one
//   suspend = 5,       -- suspends (after a short warning) so it doesn't die; 0 = never
//   plug_sound = true, -- a chime when the charger is connected / disconnected
// }
// Each step fires once per discharge; plugging in resets them and clears the alerts.
Singleton {
    id: root

    readonly property var cfg: Config.data.battery ?? ({})
    readonly property var device: UPower.displayDevice
    readonly property bool realPresent: (device?.isLaptopBattery ?? false) && (device?.isPresent ?? false)
    // 0..100 (normalise in case the backend reports 0..1)
    readonly property real realPercent: {
        const p = device?.percentage ?? 0;
        return p <= 1 ? p * 100 : p;
    }

    // dry-run testing: IPC battery simulate <percent> <charging>
    property real simPercent: -1
    property bool simCharging: false
    readonly property bool simulating: simPercent >= 0

    readonly property bool present: simulating || realPresent
    readonly property real percent: simulating ? simPercent : realPercent
    readonly property bool charging: simulating ? simCharging : present && !UPower.onBattery
    readonly property bool low: present && !charging && percent <= (cfg.low ?? 15)

    readonly property string icon: {
        if (charging)
            return "battery_charging_full";
        const bars = Math.round(percent / 100 * 6);
        return bars >= 6 ? "battery_full" : `battery_${Math.max(0, bars)}_bar`;
    }
    readonly property string summary: present ? `${Math.round(percent)}%${charging ? " · charging" : ""}` : "No battery"

    // ---------------------------------------------------------------- plug sounds
    // ignore the first few seconds (UPower filling in its state at startup)
    property bool settled: false
    Timer {
        running: true
        interval: 3000
        onTriggered: root.settled = true
    }
    onChargingChanged: {
        if (settled && present && cfg.plug_sound !== false)
            Audio.playSound(charging ? "plug" : "unplug");
        if (charging)
            resetAlerts();
        else
            Qt.callLater(check);
    }

    // ---------------------------------------------------------------- low battery
    // stage reached in this discharge: 0 none · 1 warn · 2 critical · 3 urgent · 4 suspend
    property int stage: 0
    readonly property int warnAt: cfg.warn ?? 20
    readonly property int criticalAt: cfg.critical ?? 15
    readonly property int urgentAt: cfg.urgent ?? 10
    readonly property int suspendAt: cfg.suspend ?? 5

    onPercentChanged: Qt.callLater(check)
    onPresentChanged: Qt.callLater(check)

    function check() {
        if (!present || charging || cfg.alerts === false)
            return;
        const p = Math.round(percent);
        const want = suspendAt > 0 && p <= suspendAt ? 4 : p <= urgentAt ? 3 : p <= criticalAt ? 2 : p <= warnAt ? 1 : 0;
        if (want <= stage)
            return;
        // only the highest new step shows (starting at 12% doesn't fire all of them)
        stage = want;
        if (want === 1) {
            notify(false, "Battery low", `${p}% left. Plug in soon.`, "symbol:battery_3_bar");
        } else if (want === 2) {
            persistent.show("Battery critically low", `${p}% left. Plug in now.`, "symbol:battery_alert");
        } else if (want === 3) {
            // the critical one still open: leave it; closed: a new one
            if (!persistent.open)
                persistent.show("Battery almost empty", `${p}% left. Plug in now, or save your work.`, "symbol:battery_very_low");
        } else if (want === 4) {
            notify(true, "Suspending to save your work", `${p}% left. Plug in to cancel.`, "symbol:bedtime");
            suspendTimer.restart();
        }
    }
    function resetAlerts() {
        stage = 0;
        suspendTimer.stop();
        persistent.close();
        Notifs.removeApp("Battery");
    }
    function notify(critical: bool, title: string, body: string, icon: string) {
        Quickshell.execDetached(["notify-send", "-a", "Battery", "-i", icon, "-u", critical ? "critical" : "normal", title, body]);
    }

    // a persistent alert: critical urgency (stays until ×), --wait so we know
    // when it was closed
    QtObject {
        id: persistent
        readonly property bool open: proc.running
        function show(title: string, body: string, icon: string) {
            proc.command = ["notify-send", "--wait", "-a", "Battery", "-i", icon, "-u", "critical", title, body];
            proc.running = true;
        }
        function close() {
            proc.running = false;
        }
    }
    Process {
        id: proc
    }

    Timer {
        id: suspendTimer
        interval: 10000
        onTriggered: if (!root.charging && root.present)
            Power.exec("suspend")
    }

    IpcHandler {
        target: "battery"

        function get(): string {
            return root.summary;
        }
        // only with GRIMSHELL_DRYRUN (tests): pretend a level; -1 = real again
        function simulate(percent: int, charging: bool): void {
            if (!Quickshell.env("GRIMSHELL_DRYRUN"))
                return;
            root.simCharging = charging;
            root.simPercent = percent;
        }
    }
}
