import QtQuick
import qs.services
import qs.theme
import qs.components

// Bell: dot while there are unread notifications, crossed out with DND.
// Left: notification center · Right: Do Not Disturb · Middle: clear all.
BarButton {
    id: root

    required property var item
    required property var bar

    active: Shell.isOpen("notifications", root.bar?.screen)
    tooltip: Notifs.dnd ? "Do not disturb" : Notifs.unread > 0 ? `${Notifs.unread} new` : "Notifications"
    onClicked: button => {
        if (button === "right")
            Shell.setFlag("dnd", !Notifs.dnd);
        else if (button === "middle")
            Notifs.clear();
        else {
            const p = root.mapToItem(null, 0, 0);
            Shell.toggle("notifications", root.bar?.screen, { x: p.x, w: root.width, bottom: Config.bar.position === "bottom" });
        }
    }

    MaterialIcon {
        size: Theme.barIconSize
        icon: Notifs.dnd ? "notifications_off" : "notifications"
        filled: Notifs.unread > 0
        color: Notifs.dnd ? Theme.textFaint : Theme.barInk

        Rectangle {
            visible: Notifs.unread > 0 && !Notifs.dnd
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: -1
            anchors.topMargin: 1
            width: 6
            height: 6
            radius: 3
            color: Theme.primary
        }
    }
}
