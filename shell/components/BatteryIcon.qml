import QtQuick
import qs.theme

// Horizontal battery drawn with theme colours: body, level fill, terminal nub.
Item {
    id: root

    property real level: 1 // 0..1
    property color color: Theme.ink
    property color fillColor: color

    implicitWidth: 20
    implicitHeight: 10

    Rectangle {
        id: body
        width: parent.width - 2.5
        height: parent.height
        radius: 2.5
        color: "transparent"
        border.width: 1.2
        border.color: root.color

        Rectangle {
            x: 2
            y: 2
            height: parent.height - 4
            width: Math.max(1.5, (parent.width - 4) * Math.max(0, Math.min(1, root.level)))
            radius: 1
            color: root.fillColor
            Behavior on width {
                NumberAnimation {
                    duration: Theme.durNormal
                    easing.type: Theme.easing
                }
            }
        }
    }
    Rectangle {
        anchors.left: body.right
        anchors.leftMargin: 0.5
        anchors.verticalCenter: body.verticalCenter
        width: 1.5
        height: 4
        radius: 0.75
        color: root.color
    }
}
