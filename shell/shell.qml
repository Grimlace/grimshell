//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.bar
import qs.controlcenter
import qs.dashboard
import qs.osd
import qs.spotlight
import qs.services
import qs.wallpaper

ShellRoot {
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
            ControlCenter {
                modelData: perScreen.modelData
            }
            Dashboard {
                modelData: perScreen.modelData
            }
            OsdWindow {
                modelData: perScreen.modelData
            }
            SpotlightWindow {
                modelData: perScreen.modelData
            }

            // "Awake" quick setting: inhibit idle while any bar is mapped
            IdleInhibitor {
                window: bar
                enabled: Shell.flag("awake")
            }
        }
    }
}
