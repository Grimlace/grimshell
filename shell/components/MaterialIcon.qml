import QtQuick
import qs.theme

// A Material Symbols glyph by name, e.g. MaterialIcon { icon: "wifi" }.
// Monochrome by design: coloured with a theme role (Theme.ink by default).
Text {
    property string icon
    property real size: Theme.iconSize
    property bool filled: false
    property int weight: 400

    text: icon
    // fixed square box: every glyph takes the same space, so gaps stay even
    width: size
    height: size
    color: Theme.ink
    font.family: Theme.iconFont
    font.pixelSize: size
    font.variableAxes: ({ "FILL": filled ? 1 : 0, "wght": weight, "opsz": Math.min(48, Math.max(20, size)) })
    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter

    Behavior on color {
        ColorAnimation {
            duration: Theme.durFast
        }
    }
}
