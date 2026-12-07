import QtQuick
import qs.services
import qs.theme
import qs.components

// Shows only while something records you: microphone · camera · screen.
// Hover: which apps. Options: show_names (app names next to the icons).
BarButton {
    id: root

    required property var item
    required property var bar

    readonly property bool shown: Privacy.active
    readonly property var parts: [
        { on: Privacy.screen.length > 0, icon: "screen_record", color: Theme.error, label: "Screen", apps: Privacy.screen },
        { on: Privacy.camera.length > 0, icon: "videocam", color: Theme.success, label: "Camera", apps: Privacy.camera },
        { on: Privacy.mic.length > 0, icon: "mic", color: Theme.warning, label: "Microphone", apps: Privacy.mic }
    ].filter(p => p.on)

    padX: 8
    clickable: false
    tooltip: parts.map(p => `${p.label}: ${p.apps.join(", ")}`).join("\n")

    // a soft capsule in the colour of the most serious one
    Rectangle {
        width: row.width + 14
        height: row.height + 6
        radius: height / 2
        color: Qt.alpha(root.parts[0]?.color ?? Theme.warning, 0.16)
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4
        Repeater {
            model: root.parts
            delegate: Row {
                required property var modelData
                spacing: 3
                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: modelData.icon
                    filled: true
                    size: Theme.barIconSize - 2
                    color: modelData.color
                }
                Text {
                    visible: root.item.show_names === true
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.apps.join(", ")
                    color: modelData.color
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.barFontSize - 1.5
                }
            }
        }
    }
    }
}
