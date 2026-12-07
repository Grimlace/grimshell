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

    // dots that aren't the current one: the active colour, darkened toward the
    // bar so they follow matugen / any palette
    readonly property color dotColor: Qt.tint(Theme.backgroundAlt, Qt.alpha(Theme.primary, 0.42))
    readonly property color dotHoverColor: Qt.tint(Theme.backgroundAlt, Qt.alpha(Theme.primary, 0.65))
    readonly property color emptyColor: Qt.tint(Theme.backgroundAlt, Qt.alpha(Theme.primary, 0.3))

    // the active pill is one indicator that slides between workspaces: the
    // leading edge runs ahead and the trailing one catches up, so it
    // stretches toward the new workspace and settles there
    readonly property int activeIndex: shownWorkspaces.findIndex(ws => ws.is_active)
    readonly property real spacing: 6
    readonly property real targetLeft: Math.max(0, activeIndex) * (dot + spacing)
    readonly property real targetRight: targetLeft + activeWidth
    property bool movingRight: true
    property real lastLeft: 0
    onTargetLeftChanged: {
        movingRight = targetLeft >= lastLeft;
        lastLeft = targetLeft;
    }
    property real leftEdge: targetLeft
    property real rightEdge: targetRight
    Behavior on leftEdge {
        NumberAnimation {
            duration: root.movingRight ? Theme.durSlow * 1.25 : Theme.durSlow * 0.7
            easing.type: Easing.OutCubic
        }
    }
    Behavior on rightEdge {
        NumberAnimation {
            duration: root.movingRight ? Theme.durSlow * 0.7 : Theme.durSlow * 1.25
            easing.type: Easing.OutCubic
        }
    }

    Row {
        id: dots
        spacing: root.spacing

        Item {
            // the indicator: over the dots (it takes no clicks, so they still
            // reach the dots underneath)
            parent: dots.parent
            visible: root.activeIndex >= 0
            x: dots.x + root.leftEdge
            y: dots.y + (Math.max(root.dot, 14) - root.dot) / 2
            width: Math.max(root.dot, root.rightEdge - root.leftEdge)
            height: root.dot
            z: 1

            RectangularShadow {
                anchors.fill: indicator
                radius: indicator.radius
                blur: 10
                spread: -1
                color: Theme.accentGlow
            }
            Rectangle {
                id: indicator
                anchors.fill: parent
                radius: height / 2
                color: Theme.primary
            }
        }

        Repeater {
            // keyed by workspace id so dots persist across niri updates (a
            // plain array would rebuild every dot on each event)
            model: ScriptModel {
                values: root.shownWorkspaces.map(ws => ws.id)
            }

            delegate: Item {
                id: slot

                required property var modelData // workspace id
                readonly property var ws: root.shownWorkspaces.find(w => w.id === modelData) ?? ({})
                readonly property bool active: ws.is_active ?? false
                readonly property bool occupied: Niri.windowsIn(modelData).length > 0
                readonly property bool urgent: (ws.is_urgent ?? false) && !active

                width: active ? root.activeWidth : root.dot
                height: Math.max(root.dot, 14)
                // same timing as the indicator so the dots make room as it arrives
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.durSlow
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    id: pill
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: root.dot
                    radius: height / 2
                    // the active one is drawn by the sliding indicator
                    color: slot.urgent ? Theme.error : slot.active ? "transparent" : !slot.occupied ? (dotHover.hovered ? root.emptyColor : "transparent") : dotHover.hovered ? root.dotHoverColor : root.dotColor
                    border.width: slot.occupied || slot.active || slot.urgent ? 0 : 1.5
                    border.color: root.emptyColor
                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durFast
                        }
                    }
                }

                HoverHandler {
                    id: dotHover
                    onHoveredChanged: {
                        if (hovered && root.opts.hover_preview !== false) {
                            hideTimer.stop();
                            root.previewDot = slot;
                            root.previewWs = slot.ws;
                        } else if (!hovered) {
                            hideTimer.restart();
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -3
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Niri.focusWorkspace(slot.modelData)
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
