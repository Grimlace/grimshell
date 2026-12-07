import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// Notification center: history grouped by app, slides in from the right
// under the bar. Header: Do Not Disturb · Clear all. Opening it marks
// everything read and hides the popups.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.notifications ?? ({})
    readonly property bool wanted: Shell.isOpen("notifications", modelData)
    readonly property real gap: Config.bar.margin + 8

    visible: wanted || card.opacity > 0.01
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "grimshell-notifications-center"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.close()
    }

    Surface {
        id: card

        width: Math.min(win.cfg.center_width ?? 400, win.width - win.gap * 2)
        height: Math.min(main.implicitHeight, win.height - win.gap * 2)
        anchors.top: parent.top
        anchors.topMargin: win.gap
        // animate the slide, not x (see ControlCenter)
        property real slide: win.wanted ? 0 : 56
        x: win.width - width - win.gap + slide
        opacity: win.wanted ? 1 : 0
        scale: win.wanted ? 1 : 0.985
        transformOrigin: Item.TopRight

        Behavior on slide {
            NumberAnimation {
                duration: Theme.durSlow * 1.2
                easing.type: Theme.springEasing
                easing.overshoot: Theme.springOvershoot * 0.8
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.durNormal
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        Item {
            anchors.fill: parent
            focus: win.wanted
            Keys.onEscapePressed: Shell.close()
            Keys.onDeletePressed: Notifs.clear()

            ColumnLayout {
                id: main
                anchors.fill: parent
                spacing: 0

                // header
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 14
                    Layout.bottomMargin: 10
                    spacing: 8
                    Text {
                        text: "Notifications"
                        color: Theme.text
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSize + 1
                        font.weight: Font.DemiBold
                    }
                    Text {
                        visible: Notifs.entries.length > 0
                        text: Notifs.entries.length
                        color: Theme.textFaint
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "Do not disturb"
                        color: Theme.textDim
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSizeSmall
                    }
                    Toggle {
                        checked: Notifs.dnd
                        onToggled: v => Shell.setFlag("dnd", v)
                    }
                    IconButton {
                        framed: false
                        size: 28
                        icon: "clear_all"
                        tooltip: "Clear all"
                        enabled: Notifs.entries.length > 0
                        opacity: enabled ? 1 : 0.4
                        onClicked: Notifs.clear()
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.line
                }

                Flickable {
                    id: flick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: Notifs.entries.length > 0 ? list.implicitHeight + 20 : 110
                    clip: true
                    contentHeight: list.implicitHeight + 20
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: list
                        x: 12
                        y: 10
                        width: flick.width - 24
                        spacing: 12

                        Repeater {
                            model: ScriptModel {
                                values: Notifs.groups
                            }
                            delegate: ColumnLayout {
                                id: group
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 4
                                    Text {
                                        Layout.fillWidth: true
                                        text: (group.modelData.app || "Other").toUpperCase() + (group.modelData.items.length > 1 ? `  ·  ${group.modelData.items.length}` : "")
                                        elide: Text.ElideRight
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: Theme.fontSizeTiny + 0.5
                                        font.weight: Font.DemiBold
                                        font.letterSpacing: 1
                                    }
                                    IconButton {
                                        framed: false
                                        size: 20
                                        iconSize: 14
                                        icon: "close"
                                        tooltip: "Clear " + (group.modelData.app || "these")
                                        onClicked: Notifs.removeApp(group.modelData.app)
                                    }
                                }
                                Repeater {
                                    model: group.modelData.items
                                    delegate: NotificationCard {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        entry: modelData
                                    }
                                }
                            }
                        }
                    }

                    // empty state
                    Column {
                        visible: Notifs.entries.length === 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 28
                        spacing: 6
                        MaterialIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            icon: Notifs.dnd ? "notifications_off" : "notifications"
                            size: 30
                            color: Theme.textFaint
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Notifs.dnd ? "Do not disturb is on" : "No notifications"
                            color: Theme.textFaint
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }
            }
        }
    }
}
