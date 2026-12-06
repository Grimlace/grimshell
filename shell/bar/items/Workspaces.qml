import QtQuick
import QtQuick.Effects
import Quickshell
import qs.services
import qs.theme
import qs.components

// niri workspaces as dots; the active one stretches into a pill. Hovering a
// dot previews the windows on that workspace.
// Options (workspaces = { … } or per item): show_empty, hover_preview,
// dot_size, active_width.
BarButton {
    id: root

    required property var item
    required property var bar
    readonly property var opts: Object.assign({}, Config.workspaces, item)
    readonly property string output: bar?.screen?.name ?? ""
    readonly property real dot: opts.dot_size ?? 8
    readonly property real activeWidth: opts.active_width ?? 24

    readonly property var shownWorkspaces: Niri.workspacesOn(output).filter(ws => opts.show_empty !== false || ws.is_active || Niri.windowsIn(ws.id).length > 0)

    // which workspace the preview shows (null = hidden)
    property var previewWs: null
    property Item previewDot: null

    padX: 10
    clickable: false
    hoverEnabled: false
    scrollable: true
    onScrolled: dir => Niri.focusWorkspaceOn(root.output, -dir)

    Row {
        spacing: 6

        Repeater {
            model: root.shownWorkspaces

            delegate: Item {
                id: slot

                required property var modelData
                readonly property bool active: modelData.is_active
                readonly property bool occupied: Niri.windowsIn(modelData.id).length > 0
                readonly property bool urgent: modelData.is_urgent && !active

                width: active ? root.activeWidth : root.dot
                height: Math.max(root.dot, 14)
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.durSlow
                        easing.type: Theme.springEasing
                        easing.overshoot: Theme.springOvershoot
                    }
                }

                RectangularShadow {
                    visible: slot.active
                    anchors.fill: pill
                    radius: pill.radius
                    blur: 10
                    spread: -1
                    color: Theme.accentGlow
                }

                Rectangle {
                    id: pill
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: root.dot
                    radius: height / 2
                    color: slot.urgent ? Theme.error : slot.active ? Theme.primary : !slot.occupied ? "transparent" : dotHover.hovered ? Theme.textMuted : Theme.surfaceHighest
                    border.width: slot.occupied || slot.active || slot.urgent ? 0 : 1.5
                    border.color: Theme.surfaceHigh
                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durNormal
                        }
                    }
                }

                HoverHandler {
                    id: dotHover
                    onHoveredChanged: {
                        if (hovered && root.opts.hover_preview !== false) {
                            hideTimer.stop();
                            root.previewDot = slot;
                            root.previewWs = slot.modelData;
                        } else if (!hovered) {
                            hideTimer.restart();
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -3
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Niri.focusWorkspace(slot.modelData.id)
                }
            }
        }
    }

    Timer {
        id: hideTimer
        interval: 220
        onTriggered: if (!preview.hovered)
            root.previewWs = null
    }

    WorkspacePreview {
        id: preview
        anchorItem: root.previewDot ?? root
        workspace: root.previewWs
        open: root.previewWs !== null
        onHoveredChanged: if (!hovered)
            hideTimer.restart()
    }
}
