//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.bar
import qs.controlcenter
import qs.osd
import qs.spotlight
import qs.services

ShellRoot {
    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData

            Bar {
                id: bar
                modelData: perScreen.modelData
            }
            ControlCenter {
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
