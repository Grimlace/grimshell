pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

// Session lock state and PAM authentication (the surfaces are lock/LockScreen).
// While `locked` the compositor shows only the lock surfaces; if the shell
// dies while locked, the session stays locked.
//
// Lua: lock = { pam = "login", pam_dir = nil, ... }
// IPC: grimshell ipc lock lock | isLocked   (e.g. from swayidle / hypridle)
Singleton {
    id: root

    readonly property var cfg: Config.data.lock ?? ({})
    property bool locked: false
    // right password: the surfaces play their exit animation, then finish()
    property bool unlocking: false
    readonly property bool busy: pam.active
    property string buffer: ""
    property string message: "" // error or PAM info (e.g. "Place your finger…")
    property bool messageIsError: false
    property int fails: 0

    signal failed

    function lock() {
        if (locked)
            return;
        Shell.close();
        buffer = "";
        message = "";
        fails = 0;
        unlocking = false;
        locked = true;
    }
    function submit() {
        if (!locked || busy || unlocking || buffer === "")
            return;
        message = "";
        if (!pam.start()) {
            message = "Couldn't start authentication";
            messageIsError = true;
        }
    }
    // called by a surface when its exit animation is done
    function finish() {
        if (!unlocking)
            return;
        safety.stop();
        locked = false;
        unlocking = false;
        message = "";
    }

    PamContext {
        id: pam
        // GRIMSHELL_PAM_* only exist in the test harness (a fake PAM service)
        config: Quickshell.env("GRIMSHELL_PAM_SERVICE") || root.cfg.pam || "login"
        configDirectory: Quickshell.env("GRIMSHELL_PAM_DIR") || root.cfg.pam_dir || "/etc/pam.d"

        onPamMessage: {
            if (responseRequired) {
                respond(root.buffer);
            } else if (message) {
                root.message = message;
                root.messageIsError = messageIsError;
            }
        }
        onCompleted: result => {
            root.buffer = "";
            if (result === PamResult.Success) {
                root.message = "";
                root.unlocking = true;
                safety.restart();
            } else {
                root.fails++;
                root.message = root.fails > 1 ? `Wrong password (${root.fails})` : "Wrong password";
                root.messageIsError = true;
                root.failed();
            }
        }
        onError: err => {
            root.buffer = "";
            root.message = "Authentication error: " + PamError.toString(err);
            root.messageIsError = true;
            root.failed();
        }
    }

    // if no surface reports back (nothing mapped), unlock anyway
    Timer {
        id: safety
        interval: 3000
        onTriggered: root.finish()
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lock();
        }
        function isLocked(): bool {
            return root.locked;
        }
    }
}
