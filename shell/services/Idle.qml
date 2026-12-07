pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Idle: after a while without input, lock, then turn the screens off, then
// suspend. Each step in minutes; 0 / false = never. Apps that keep the screen
// on (video players) and the "Awake" quick setting pause all of it.
// Also locks before the machine sleeps (lid, suspend key, systemctl suspend).
// Lua: idle = { enabled, lock = 5, screen_off = 10, suspend = 0, lock_before_sleep = true }
// IPC: grimshell ipc idle enable | disable | toggle | get
Singleton {
    id: root

    readonly property var cfg: Config.data.idle ?? ({})
    // the config's switch, overridden by IPC / the quick setting until restart
    property var override: null
    readonly property bool enabled: override ?? (cfg.enabled !== false)
    readonly property bool dryRun: (Quickshell.env("GRIMSHELL_DRYRUN") ?? "") !== ""

    function minutes(v): real {
        const n = Number(v);
        return v === false || !(n > 0) ? 0 : n;
    }
    readonly property real lockAfter: minutes(cfg.lock ?? 5)
    readonly property real offAfter: minutes(cfg.screen_off ?? 10)
    readonly property real suspendAfter: minutes(cfg.suspend ?? 0)

    IdleMonitor {
        id: lockMon
        enabled: root.enabled && root.lockAfter > 0
        timeout: Math.round(root.lockAfter * 60)
        respectInhibitors: true
        onIsIdleChanged: if (isIdle)
            Lock.lock()
    }
    IdleMonitor {
        id: offMon
        enabled: root.enabled && root.offAfter > 0
        timeout: Math.round(root.offAfter * 60)
        respectInhibitors: true
        onIsIdleChanged: Niri.action(isIdle ? { PowerOffMonitors: {} } : { PowerOnMonitors: {} })
    }
    IdleMonitor {
        id: suspendMon
        enabled: root.enabled && root.suspendAfter > 0
        timeout: Math.round(root.suspendAfter * 60)
        respectInhibitors: true
        onIsIdleChanged: if (isIdle)
            Power.exec("suspend")
    }

    // ---- lock before sleep: hold a logind "delay" inhibitor; when sleep is
    // announced, lock, then let go so the machine can sleep. Not in test runs:
    // that would be the real system's logind.
    readonly property bool sleepHook: cfg.lock_before_sleep !== false && !dryRun
    property bool sleeping: false
    Process {
        running: root.sleepHook && !root.sleeping
        command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=grimshell", "--why=Lock the screen first", "sleep", "infinity"]
    }
    Process {
        running: root.sleepHook
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1", "--object-path", "/org/freedesktop/login1"]
        stdout: SplitParser {
            onRead: line => {
                if (!line.includes("PrepareForSleep"))
                    return;
                if (line.includes("(true")) {
                    Lock.lock();
                    release.restart();
                } else {
                    release.stop();
                    root.sleeping = false;
                }
            }
        }
    }
    // give the lock surface a moment to show before releasing the inhibitor
    Timer {
        id: release
        interval: 400
        onTriggered: root.sleeping = true
    }

    IpcHandler {
        target: "idle"

        function enable(): void {
            root.override = true;
        }
        function disable(): void {
            root.override = false;
        }
        function toggle(): void {
            root.override = !root.enabled;
        }
        function get(): string {
            if (!root.enabled)
                return "off";
            const f = m => m > 0 ? `${m} min` : "never";
            return `lock ${f(root.lockAfter)}, screen off ${f(root.offAfter)}, suspend ${f(root.suspendAfter)}`;
        }
    }
}
