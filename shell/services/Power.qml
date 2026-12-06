pragma Singleton

import QtQuick
import Quickshell

// Power actions shared by the power menu and the lock screen.
// Commands come from powermenu.commands; "lock" without a command uses
// grimshell's own lock screen. GRIMSHELL_DRYRUN (the test harness) only logs.
Singleton {
    id: root

    readonly property var cfg: Config.data.powermenu ?? ({})
    readonly property var known: ({
            lock: { label: "Lock", icon: "lock" },
            suspend: { label: "Suspend", icon: "bedtime" },
            hibernate: { label: "Hibernate", icon: "downloading" },
            logout: { label: "Log out", icon: "logout" },
            reboot: { label: "Restart", icon: "restart_alt" },
            poweroff: { label: "Shut down", icon: "power_settings_new" }
        })

    function exec(a: string) {
        const cmd = (cfg.commands ?? {})[a];
        if (a === "lock" && (!cmd || cmd.length === 0))
            return Lock.lock();
        if (!cmd || cmd.length === 0)
            return console.warn(`[power] no command for "${a}"`);
        if (Quickshell.env("GRIMSHELL_DRYRUN"))
            return console.info(`[power] dry run: ${a}: ${cmd.join(" ")}`);
        Quickshell.execDetached(cmd);
    }
}
