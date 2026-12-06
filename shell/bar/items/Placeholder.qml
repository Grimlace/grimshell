import QtQuick
import qs.theme
import qs.components

// Stand-in for items not built yet: a muted icon (or the id if unknown).
BarButton {
    id: root

    required property var item
    required property var bar
    readonly property var icons: ({
            notifications: "notifications",
            clipboard: "content_paste"
        })
    readonly property string icon: icons[item.id] ?? ""

    tooltip: `${item.id} (not implemented yet)`
    clickable: false

    // Row (not loose children): hidden children must not count toward the size
    Row {
        MaterialIcon {
            visible: root.icon !== ""
            icon: root.icon
            color: Theme.textFaint
        }
        Text {
            visible: root.icon === ""
            text: root.item.id
            color: Theme.textFaint
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }
    }
}
