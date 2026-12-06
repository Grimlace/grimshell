import QtQuick
import Quickshell
import qs.services
import qs.theme
import qs.components

// Popup listing the windows of a workspace. Click a row to focus it,
// middle click to close it.
PopupWindow {
    id: root

    property Item anchorItem
    property var workspace: null
    property bool open: false
    readonly property bool hovered: hover.hovered
    readonly property var windows: shownWs ? Niri.windowsIn(shownWs.id) : []
    readonly property real m: card.shadowMargin

    // keep the last content while fading out
    property var shownWs: null
    onAnchorItemChanged: if (typeof anchor.updateAnchor === "function")
        anchor.updateAnchor()
    onWorkspaceChanged: if (workspace)
        shownWs = workspace

    anchor.item: anchorItem
    anchor.rect.x: -m - 10
    anchor.rect.y: (anchorItem?.height ?? 0) + 10 - m
    implicitWidth: 260 + m * 2
    implicitHeight: content.implicitHeight + 12 + m * 2
    color: "transparent"
    visible: open || card.opacity > 0

    HoverHandler {
        id: hover
    }

    Surface {
        id: card
        x: root.m
        y: root.m
        width: 260
        height: content.implicitHeight + 12
        radius: Theme.radiusMd
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.96
        transformOrigin: Item.TopLeft
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durFast
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.springEasing
                easing.overshoot: Theme.springOvershoot
            }
        }

        Column {
            id: content
            x: 6
            y: 6
            width: parent.width - 12

            Row {
                width: parent.width
                height: 26
                leftPadding: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 80
                    text: `WORKSPACE ${root.shownWs?.name || root.shownWs?.idx || ""}`
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                    font.letterSpacing: 1
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 64
                    horizontalAlignment: Text.AlignRight
                    text: `${root.windows.length} window${root.windows.length === 1 ? "" : "s"}`
                    color: Theme.textFaint
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                }
            }

            Text {
                visible: root.windows.length === 0
                leftPadding: 8
                bottomPadding: 6
                text: "No windows"
                color: Theme.textFaint
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }

            Repeater {
                model: root.windows

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    width: content.width
                    height: 30
                    radius: Theme.radiusSm
                    color: modelData.is_focused ? Theme.accentSoft : rowHover.hovered ? Theme.hover : "transparent"

                    HoverHandler {
                        id: rowHover
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 8
                        spacing: 9

                        AppIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            appId: row.modelData.app_id ?? ""
                            size: 16
                        }
                        Text {
                            id: appName
                            anchors.verticalCenter: parent.verticalCenter
                            text: DesktopEntries.heuristicLookup(row.modelData.app_id ?? "")?.name ?? row.modelData.app_id ?? ""
                            color: Theme.text
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontSizeSmall
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, row.width - 52 - appName.implicitWidth)
                            elide: Text.ElideRight
                            text: row.modelData.title ?? ""
                            color: Theme.textDim
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: e => e.button === Qt.MiddleButton ? Niri.closeWindow(row.modelData.id) : Niri.focusWindow(row.modelData.id)
                    }
                }
            }
        }
    }
}
