import QtQuick
import QtQuick.Effects
import qs.theme

// Big slider (control center): the whole capsule is the track, the fill ends
// in an accent edge. Drag / click sets, wheel steps, middle click → middleClicked.
Item {
    id: root

    property string icon
    property string label
    property real value: 0 // 0..1
    property bool muted: false
    property string valueText: `${Math.round(value * 100)}%`

    signal moved(real value)
    signal scrolled(int direction)
    signal middleClicked
    signal iconClicked

    implicitHeight: 40
    implicitWidth: 200

    // the track's rounded shape; the fill and its accent edge are masked to
    // it (clip alone cuts to a square box, so the corners would poke out)
    Rectangle {
        id: shape
        anchors.fill: parent
        radius: Theme.radiusMd
        visible: false
        layer.enabled: true
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: Theme.radiusMd
        color: Theme.surface
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: shape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }

        Rectangle {
            id: fill
            width: Math.max(0, Math.min(1, root.value)) * parent.width
            height: parent.height
            visible: width > 0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Qt.alpha(Theme.primary, root.muted ? 0.04 : 0.1)
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha(Theme.primary, root.muted ? 0.08 : 0.26)
                }
            }
            Behavior on width {
                enabled: !mouse.pressed
                NumberAnimation {
                    duration: Theme.durFast
                    easing.type: Theme.easing
                }
            }
            Rectangle {
                anchors.right: parent.right
                width: 2
                height: parent.height
                color: root.muted ? Theme.textFaint : Theme.primary
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        preventStealing: true
        function apply(x) {
            root.moved(Math.max(0, Math.min(1, x / root.width)));
        }
        onPressed: e => {
            if (e.button === Qt.MiddleButton)
                root.middleClicked();
            else if (e.x < 40)
                root.iconClicked();
            else
                apply(e.x);
        }
        onPositionChanged: e => {
            if (pressed && pressedButtons & Qt.LeftButton && e.x >= 40)
                apply(e.x);
        }
        onWheel: w => root.scrolled(w.angleDelta.y > 0 ? 1 : -1)
    }

    Row {
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        MaterialIcon {
            icon: root.icon
            size: 19
            color: root.muted ? Theme.textMuted : Theme.text
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: root.label
            color: Theme.text
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSize
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: root.valueText
        color: Theme.textDim
        font.family: Theme.fontMono
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
    }
}
