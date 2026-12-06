import QtQuick
import qs.theme

// Square icon button with a hairline frame. `danger` turns it red on hover.
Item {
    id: root

    property string icon
    property real size: 32
    property real iconSize: 18
    property bool framed: true
    property bool danger: false
    property bool active: false
    property bool filled: false
    property string tooltip: ""
    readonly property bool hovered: mouse.containsMouse

    signal clicked(string button)

    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm + 3
        color: root.active ? Theme.accentSoft : mouse.pressed ? Theme.pressed : root.hovered ? Theme.hover : "transparent"
        border.width: root.framed || root.active ? 1 : 0
        border.color: root.active ? Theme.accentLine : root.danger && root.hovered ? Qt.alpha(Theme.error, 0.5) : Theme.frameStrong
        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }

    MaterialIcon {
        anchors.centerIn: parent
        icon: root.icon
        size: root.iconSize
        filled: root.filled
        color: root.danger && root.hovered ? Theme.error : root.active ? Theme.primary : root.hovered ? Theme.text : Theme.ink
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: e => root.clicked(e.button === Qt.RightButton ? "right" : e.button === Qt.MiddleButton ? "middle" : "left")
    }

    Tooltip {
        target: root
        text: root.tooltip
        show: root.hovered
    }
}
