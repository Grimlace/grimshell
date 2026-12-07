import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// Notification center: history grouped by app. Header: Do Not Disturb ·
// Clear all. Opened from the bar's bell it drops down from the bell; opened
// from a keybind / IPC (grimshell ipc shell toggle notifications) it is larger
// and sits in the middle of a dimmed screen. Opening it marks everything read
// and hides the popups.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.notifications ?? ({})
    readonly property bool wanted: Shell.isOpen("notifications", modelData)
    // frozen while closing so the card leaves the way it came
    property var origin: null
    readonly property bool dropdown: origin !== null
    readonly property real gap: Config.bar.margin + 8
    readonly property real barSpace: Config.bar.height + Config.bar.margin
    onWantedChanged: if (wanted)
        origin = Shell.origin

    visible: wanted || card.opacity > 0.01
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: dropdown ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.namespace: "grimshell-notifications-center"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // dim (centred only) + click outside closes
    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        opacity: win.wanted && !win.dropdown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: Shell.close()
    }

    // where the card rests
    readonly property real cardW: dropdown ? Math.min(cfg.center_width ?? 400, width - gap * 2) : Math.min(cfg.center_width_large ?? 560, width - gap * 2)
    readonly property real maxH: dropdown ? height - barSpace - gap * 1.5 : height * (cfg.center_height_large ?? 0.75)
    readonly property real restX: dropdown ? Math.max(gap, Math.min(width - cardW - gap, origin.x + origin.w / 2 - cardW / 2)) : (width - cardW) / 2
    readonly property real restY: !dropdown ? (height - card.height) / 2 : origin.bottom ? height - barSpace - gap / 2 - card.height : barSpace + gap / 2

    // dropdown: revealed by sliding out from under the bar
    Item {
        id: reveal
        x: win.restX - card.shadowMargin
        y: win.dropdown && win.origin.bottom ? win.restY - card.shadowMargin : win.restY
        width: card.width + card.shadowMargin * 2
        height: card.height + card.shadowMargin
        clip: win.dropdown

        Surface {
            id: card

            width: win.cardW
            height: Math.min(main.implicitHeight, win.maxH)
            x: shadowMargin
            readonly property real hiddenY: win.dropdown ? (win.origin.bottom ? card.height + shadowMargin : -card.height - 4) : 0
            y: (win.dropdown && win.origin.bottom ? shadowMargin : 0) + (win.wanted ? 0 : hiddenY)
            opacity: win.wanted ? 1 : 0
            scale: win.dropdown || win.wanted ? 1 : 0.94

            Behavior on y {
                NumberAnimation {
                    duration: Theme.durSlow
                    easing.type: win.wanted ? Theme.springEasing : Theme.easing
                    easing.overshoot: Theme.springOvershoot * 0.6
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: win.dropdown ? Theme.durSlow : Theme.durNormal
                    easing.type: Theme.easing
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: Theme.durNormal
                    easing.type: Theme.springEasing
                    easing.overshoot: Theme.springOvershoot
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
}
