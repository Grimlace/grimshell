import QtQuick
import qs.theme

// Small switch. Emits toggled(newValue); the owner sets `checked`.
Item {
    id: root

    property bool checked: false
    signal toggled(bool value)

    implicitWidth: 30
    implicitHeight: 17

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Qt.alpha(Theme.primary, 0.45) : Theme.track
        Behavior on color {
            ColorAnimation {
                duration: Theme.durNormal
            }
        }

        Rectangle {
            width: 13
            height: 13
            radius: 6.5
            y: 2
            x: root.checked ? parent.width - width - 2 : 2
            color: root.checked ? Theme.text : Theme.textMuted
            Behavior on x {
                NumberAnimation {
                    duration: Theme.durSlow
                    easing.type: Theme.springEasing
                    easing.overshoot: Theme.springOvershoot
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
