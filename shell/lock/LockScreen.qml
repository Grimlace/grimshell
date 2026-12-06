import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The session lock (ext-session-lock): one LockSurface per screen while
// Lock.locked. Lock with Lock.lock(), the power menu, the bar's power button
// (right click) or `grimshell ipc lock lock`.
Scope {
    WlSessionLock {
        locked: Lock.locked

        LockSurface {}
    }
}
