import QtQuick
import qs.theme

// Quick setting tile: icon + label, accent when on.
Item {
    id: root

    property string icon
    property string label
    property bool on: false
    property string tooltip: ""
    readonly property bool hovered: mouse.containsMouse
    signal clicked(string button)

    implicitHeight: 36
    implicitWidth: 120

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm + 3
        color: root.on ? Theme.accentSoft : mouse.pressed ? Theme.pressed : "transparent"
        border.width: 1
        border.color: root.on ? Theme.accentLine : root.hovered ? Theme.frameStrong : Theme.frame
        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }
    Row {
        // icon-only or label-only tiles are centred
        x: root.icon === "" || root.label === "" ? Math.round((root.width - width) / 2) : 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        MaterialIcon {
            icon: root.icon
            visible: root.icon !== ""
            size: 17
            filled: root.on
            color: root.on ? Theme.primary : root.hovered ? Theme.text : Theme.ink
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: root.label
            visible: root.label !== ""
            color: root.on || root.hovered ? Theme.text : Theme.textDim
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSizeSmall
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => root.clicked(e.button === Qt.RightButton ? "right" : "left")
    }
    Tooltip {
        target: root
        text: root.tooltip
        show: root.hovered
    }
}
