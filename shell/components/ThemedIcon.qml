import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.theme

// An image icon (app, tray). With theme.icons = "mono" it is tinted toward
// Theme.ink so it sits with the palette; "color" shows it as-is.
IconImage {
    id: root

    property bool mono: Theme.monoIcons
    property color tint: Theme.ink

    asynchronous: true
    layer.enabled: mono
    layer.effect: MultiEffect {
        saturation: -1
        colorization: 0.55
        colorizationColor: root.tint
        brightness: Theme.dark ? 0.05 : -0.05
    }
}
