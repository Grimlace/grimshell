import QtQuick
import Quickshell
import qs.theme

// Small tooltip below (or above) its target after a short delay.
PopupWindow {
    id: root

    required property Item target
    property string text: ""
    property bool show: false
    property bool above: false

    anchor.item: target
    anchor.rect.x: target.width / 2 - implicitWidth / 2
    anchor.rect.y: above ? -implicitHeight - 6 : target.height + 6
    implicitWidth: label.implicitWidth + 18
    implicitHeight: label.implicitHeight + 10
    color: "transparent"
    visible: ready && show && text !== ""

    property bool ready: false
    Timer {
        running: root.show
        interval: 500
        onTriggered: root.ready = true
        onRunningChanged: if (!running)
            root.ready = false
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: Theme.popup
        border.width: 1
        border.color: Theme.popupBorder

        Text {
            id: label
            anchors.centerIn: parent
            text: root.text
            color: Theme.text
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSizeSmall
        }
    }
}
