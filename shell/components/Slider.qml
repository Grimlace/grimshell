import QtQuick
import qs.theme

// Thin slider with a bar knob. value 0..1; emits moved(v) while dragging,
// scrolled(dir) on wheel. `highlight` tints the fill with the accent.
Item {
    id: root

    property real value: 0
    property bool highlight: false
    property bool muted: false
    readonly property bool active: mouse.containsMouse || mouse.pressed

    signal moved(real value)
    signal scrolled(int direction)

    implicitHeight: 20
    implicitWidth: 120

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        radius: 2
        color: Theme.track

        Rectangle {
            width: Math.max(0, Math.min(1, root.value)) * parent.width
            height: parent.height
            radius: 2
            color: root.muted ? Theme.textFaint : root.highlight || root.active ? Theme.primary : Theme.trackFill
            Behavior on color {
                ColorAnimation {
                    duration: Theme.durFast
                }
            }
        }
    }

    Rectangle {
        x: Math.max(0, Math.min(1, root.value)) * root.width - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 4
        height: root.active ? 18 : 14
        radius: 2
        color: Theme.knob
        Behavior on height {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.springEasing
                easing.overshoot: Theme.springOvershoot * 1.6
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.topMargin: -4
        anchors.bottomMargin: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function apply(x) {
            root.moved(Math.max(0, Math.min(1, x / root.width)));
        }
        onPressed: e => apply(e.x)
        onPositionChanged: e => {
            if (pressed)
                apply(e.x);
        }
        onWheel: w => root.scrolled(w.angleDelta.y > 0 ? 1 : -1)
    }
}
