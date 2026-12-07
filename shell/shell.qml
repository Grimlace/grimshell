//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.bar
import qs.controlcenter
import qs.dashboard
import qs.lock
import qs.notifications
import qs.osd
import qs.powermenu
import qs.clipboard
import qs.polkit
import qs.spotlight
import qs.services
import qs.settings
import qs.wallpaper

ShellRoot {
    id: root
    // dev: how long startup takes (GRIMSHELL_T0 = launch time in ms, set by dev/niri.kdl)
    readonly property real t0: Number(Quickshell.env("GRIMSHELL_T0") ?? 0)
    Component.onCompleted: if (t0 > 0)
        console.info(`[timing] shell built after ${Date.now() - t0} ms`)
    Connections {
        target: Config
        enabled: root.t0 > 0
        function onReadyChanged() {
            console.info(`[timing] config ready after ${Date.now() - root.t0} ms`);
        }
    }

    LockScreen {}
    // admin password prompts (polkit.enabled); not in test runs (GRIMSHELL_DRYRUN)
    LazyLoader {
        active: Config.ready && (Config.data.polkit?.enabled ?? true) && (!Quickshell.env("GRIMSHELL_DRYRUN") || !!Quickshell.env("GRIMSHELL_POLKIT_PREVIEW"))
        PolkitDialog {}
    }
    // idle: lock / screens off / suspend
    readonly property bool idleOn: Config.ready && Idle.enabled
    // niri window looks (gaps, corners, borders) written from the theme
    readonly property bool niriLookOn: NiriLook.enabled
    // services that must run from the start (the clipboard watcher keeps history)
    readonly property bool clipboardOn: Config.ready && Clipboard.enabled
    // the settings window exists only while open
    LazyLoader {
        active: Settings.open
        SettingsWindow {}
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData

            WallpaperWindow {
                modelData: perScreen.modelData
            }
            WallpaperWindow {
                modelData: perScreen.modelData
                backdrop: true
            }
            Bar {
                id: bar
                modelData: perScreen.modelData
            }
            // Panels are built in the background after the bar and wallpaper are
            // up (activeAsync), so they don't slow startup; opening one before
            // that finishes just completes it on the spot.
            LazyLoader {
                activeAsync: true
                ControlCenter {
                    modelData: perScreen.modelData
                }
            }
            LazyLoader {
                activeAsync: true
                QuickPanel {
                    modelData: perScreen.modelData
                }
            }
            LazyLoader {
                activeAsync: true
                Dashboard {
                    modelData: perScreen.modelData
                }
            }
            LazyLoader {
                activeAsync: true
                SpotlightWindow {
                    modelData: perScreen.modelData
                }
            }
            Popups {
                modelData: perScreen.modelData
            }
            LazyLoader {
                activeAsync: true
                NotificationCenter {
                    modelData: perScreen.modelData
                }
            }
            LazyLoader {
                activeAsync: true
                PowerMenu {
                    modelData: perScreen.modelData
                }
            }
            LazyLoader {
                activeAsync: true
                TrayMenu {
                    modelData: perScreen.modelData
                }
            }
            LazyLoader {
                activeAsync: true
                ClipboardPanel {
                    modelData: perScreen.modelData
                }
            }
            LazyLoader {
                activeAsync: true
                OsdWindow {
                    modelData: perScreen.modelData
                }
            }

            // "Awake" quick setting: inhibit idle while any bar is mapped
            IdleInhibitor {
                window: bar
                enabled: Shell.flag("awake")
            }
        }
    }
}
