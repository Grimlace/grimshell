import QtQuick
import qs.services
import qs.theme
import qs.components

// App launcher: opens spotlight on Apps (right click: on everything).
// Options: icon (Material Symbols name), category ("apps" | "all" | "files" | "content").
BarButton {
    id: root

    required property var item
    required property var bar

    tooltip: "Apps"
    active: Shell.isOpen("spotlight", root.bar?.screen)
    onClicked: button => {
        if (!Shell.isOpen("spotlight"))
            Search.nextCategory = button === "right" ? "all" : (root.item.category ?? "apps");
        Shell.toggle("spotlight", root.bar?.screen);
    }

    MaterialIcon {
        icon: root.item.icon ?? "apps"
        size: Theme.barIconSize
        filled: root.active
        color: Theme.barInk
    }
}
