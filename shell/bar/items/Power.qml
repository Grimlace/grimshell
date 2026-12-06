import QtQuick
import qs.services
import qs.theme
import qs.components

BarButton {
    id: root

    required property var item
    required property var bar

    tooltip: "Power"
    onClicked: button => Shell.toggle(button === "right" ? "lock" : "powermenu", root.bar?.screen)

    MaterialIcon {
        icon: "power_settings_new"
        color: root.hovered ? Theme.error : Theme.ink
    }
}
