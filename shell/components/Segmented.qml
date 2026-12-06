import QtQuick
import qs.theme

// Segmented choice with a springy knob. options: [{ key, label }]
Item {
    id: root

    property var options: []
    property string current
    signal picked(string key)

    readonly property int index: Math.max(0, options.findIndex(o => o.key === current))

    implicitHeight: 32
    implicitWidth: 240

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm + 3
        color: Theme.surface
    }
    Rectangle {
        readonly property real segW: (root.width - 6) / Math.max(1, root.options.length)
        x: 3 + root.index * segW
        y: 3
        width: segW
        height: root.height - 6
        radius: Theme.radiusSm + 1
        color: Theme.surfaceHighest
        visible: root.options.some(o => o.key === root.current)
        Behavior on x {
            NumberAnimation {
                duration: Theme.durSlow
                easing.type: Theme.springEasing
                easing.overshoot: Theme.springOvershoot
            }
        }
    }
    Row {
        x: 3
        y: 3
        Repeater {
            model: root.options
            delegate: Item {
                required property var modelData
                width: (root.width - 6) / Math.max(1, root.options.length)
                height: root.height - 6
                Text {
                    anchors.centerIn: parent
                    text: parent.modelData.label
                    color: parent.modelData.key === root.current ? Theme.text : Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durNormal
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(parent.modelData.key)
                }
            }
        }
    }
}
