import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme

// Notification popups: a stack of toasts at the top right, under the bar,
// newest on top. Shown on notifications.screen, else the focused output.
// Each one times out (paused while hovered); critical ones stay by default.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.notifications ?? ({})
    readonly property string target: cfg.screen ?? Niri.focusedWorkspace?.output ?? Quickshell.screens[0]?.name ?? ""
    readonly property bool here: modelData.name === target || (Quickshell.screens.length === 1)
    readonly property real gap: Config.bar.margin + 8

    visible: here && stack.count > 0
    color: "transparent"
    anchors {
        top: true
        right: true
    }
    margins.top: gap
    margins.right: gap
    implicitWidth: (cfg.width ?? 360) + 24
    implicitHeight: Math.max(1, column.implicitHeight + 24)
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "grimshell-notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // only the cards take input
    mask: Region {
        item: column
    }

    Column {
        id: column
        width: win.cfg.width ?? 360
        spacing: 8

        Repeater {
            id: stack
            model: ScriptModel {
                values: Notifs.popups.slice().reverse()
            }
            delegate: Item {
                id: slot
                required property int modelData
                readonly property var entry: Notifs.entry(modelData)
                readonly property int timeout: entry ? Notifs.timeoutFor(entry) : 0
                width: column.width
                height: entry ? card.implicitHeight : 0
                visible: entry !== null

                NotificationCard {
                    id: card
                    width: parent.width
                    height: parent.height
                    entry: slot.entry ?? ({ actions: [], app: "", summary: "", body: "", image: "", appIcon: "", urgency: "normal", time: 0 })
                    popup: true
                    progress: life.progress

                    // slide in from the right
                    opacity: 0
                    x: 40
                    Component.onCompleted: {
                        opacity = 1;
                        x = 0;
                    }
                    Behavior on x {
                        NumberAnimation {
                            duration: Theme.durSlow
                            easing.type: Theme.springEasing
                            easing.overshoot: Theme.springOvershoot * 0.8
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durNormal
                        }
                    }
                }

                QtObject {
                    id: life
                    property real progress: 0
                }
                NumberAnimation {
                    id: countdown
                    target: life
                    property: "progress"
                    from: 0
                    to: 1
                    duration: Math.max(1, slot.timeout)
                    running: slot.timeout > 0
                    paused: running && card.hovered
                    onFinished: Notifs.hidePopup(slot.modelData)
                }
                // an app replaced it (same key, new content): start over
                readonly property real stamp: entry?.time ?? 0
                onStampChanged: if (countdown.running)
                    countdown.restart()
            }
        }
    }
}
