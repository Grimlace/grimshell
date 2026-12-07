import QtQuick
import qs.services
import qs.theme
import qs.components

// Left: power menu (drops down from here) · Right: lock.
BarButton {
    id: root

    required property var item
    required property var bar

    tooltip: "Power"
    active: Shell.isOpen("powermenu", root.bar?.screen)
    onClicked: button => {
        if (button === "right")
            return Lock.lock();
        const p = root.mapToItem(null, 0, 0);
        Shell.toggle("powermenu", root.bar?.screen, { x: p.x, w: root.width, bottom: Config.bar.position === "bottom" });
    }

    MaterialIcon {
        size: Theme.barIconSize
        icon: "power_settings_new"
        color: root.hovered || root.active ? Theme.error : Theme.barInk
    }
}
