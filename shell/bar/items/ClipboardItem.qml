import QtQuick
import qs.services
import qs.theme
import qs.components

// Clipboard history: drops down from here. Middle click: clear the history.
BarButton {
    id: root

    required property var item
    required property var bar

    readonly property bool shown: Clipboard.enabled
    tooltip: "Clipboard"
    active: Shell.isOpen("clipboard", root.bar?.screen)
    onClicked: button => {
        if (button === "middle")
            return Clipboard.clear();
        const p = root.mapToItem(null, 0, 0);
        Shell.toggle("clipboard", root.bar?.screen, { x: p.x, w: root.width, bottom: Config.bar.position === "bottom" });
    }

    MaterialIcon {
        icon: root.item.icon ?? "content_paste"
        size: Theme.barIconSize
        filled: root.active
        color: Theme.barInk
    }
}
