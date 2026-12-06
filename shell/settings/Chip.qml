import QtQuick
import qs.theme
import qs.components

// A pill button for choices and multi-select sets.
Rectangle {
    id: root

    property string text
    property string icon
    property bool on: false
    property bool check: false // shows a check mark when on
    property string fontFamily: Theme.fontUi
    signal clicked

    implicitWidth: content.implicitWidth + 22
    implicitHeight: 30
    radius: height / 2
    color: on ? Theme.accentSoft : mouse.containsMouse ? Theme.hover : Theme.surface
    border.width: 1
    border.color: on ? Theme.accentLine : Theme.frame
    Behavior on color {
        ColorAnimation {
            duration: Theme.durFast
        }
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 5
        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== "" || (root.check && root.on)
            icon: root.check && root.on ? "check" : root.icon
            size: 15
            color: root.on ? Theme.primary : Theme.ink
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.on ? Theme.text : Theme.textDim
            font.family: root.fontFamily
            font.pixelSize: Theme.fontSize - 1
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
