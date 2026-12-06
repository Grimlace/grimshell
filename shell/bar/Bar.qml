import QtQuick
import Quickshell
import qs.services
import qs.theme

// One bar per screen. Geometry comes from Config.bar so future styles
// (islands, rounded, screen margins) are settings, not rewrites.
//
// Layout: items flow in three rows (left / center / right). An item with
// `at = <0-100>` leaves its row and is centred at that % of the bar width.
// All blocks keep their order and are pushed apart so they never overlap.
PanelWindow {
    id: panel

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.bar
    readonly property bool atBottom: cfg.position === "bottom"

    function flowing(list) {
        return (list ?? []).filter(i => i.at === undefined || i.at === null);
    }
    readonly property var anchored: ["left", "center", "right"].reduce((acc, side) => acc.concat((cfg[side] ?? []).filter(i => typeof i.at === "number")), [])

    anchors {
        top: !atBottom
        bottom: atBottom
        left: true
        right: true
    }
    implicitHeight: cfg.height + cfg.margin
    color: "transparent"

    Rectangle {
        id: background
        anchors {
            fill: parent
            topMargin: panel.atBottom ? 0 : panel.cfg.margin
            bottomMargin: panel.atBottom ? panel.cfg.margin : 0
            leftMargin: panel.cfg.margin
            rightMargin: panel.cfg.margin
        }
        radius: panel.cfg.radius
        color: Theme.glass

        // hairline on the edge facing the desktop
        Rectangle {
            visible: panel.cfg.border !== false && panel.cfg.margin === 0
            anchors {
                left: parent.left
                right: parent.right
                top: panel.atBottom ? parent.top : undefined
                bottom: panel.atBottom ? undefined : parent.bottom
            }
            height: 1
            color: Theme.line
        }

        // wheel on empty bar space: bar.scroll = "workspaces" (default) | "volume" | "none".
        // Touchpads send small steps; they add up to one notch (120) per switch.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            property real acc: 0
            onWheel: w => {
                const mode = panel.cfg.scroll ?? "workspaces";
                if (mode === "none")
                    return;
                acc += w.angleDelta.y !== 0 ? w.angleDelta.y : -w.angleDelta.x;
                if (Math.abs(acc) < 120)
                    return;
                const dir = acc > 0 ? 1 : -1;
                acc = 0;
                if (mode === "volume")
                    Audio.changeVolume(dir);
                else
                    Niri.focusWorkspaceOn(panel.screen?.name ?? "", -dir);
            }
        }

        Item {
            id: content
            anchors {
                fill: parent
                leftMargin: panel.cfg.padding
                rightMargin: panel.cfg.padding
            }

            property bool animate: false

            function requestLayout() {
                Qt.callLater(layout);
            }

            function layout() {
                const W = width, sp = panel.cfg.spacing;
                const blocks = [];
                const add = (item, x, order) => {
                    if (item && item.visible && item.width > 0)
                        blocks.push({ item, x, w: item.width, order });
                };
                add(leftRow, 0, 0);
                add(centerRow, (W - centerRow.width) / 2, 1);
                for (let i = 0; i < anchoredRepeater.count; i++) {
                    const it = anchoredRepeater.itemAt(i);
                    if (it)
                        add(it, Math.max(0, Math.min(100, it.at)) / 100 * W - it.width / 2, 1);
                }
                add(rightRow, W - rightRow.width, 2);

                // desired position order; rows win ties (left first, right last)
                blocks.sort((a, b) => a.x - b.x || a.order - b.order);

                // push right to remove overlaps...
                for (let i = 0; i < blocks.length; i++) {
                    if (i === 0)
                        blocks[i].x = Math.max(0, blocks[i].x);
                    else
                        blocks[i].x = Math.max(blocks[i].x, blocks[i - 1].x + blocks[i - 1].w + sp);
                }
                // ...then pull back from the right edge
                for (let i = blocks.length - 1; i >= 0; i--) {
                    const limit = i === blocks.length - 1 ? W : blocks[i + 1].x - sp;
                    blocks[i].x = Math.max(0, Math.min(blocks[i].x, limit - blocks[i].w));
                }

                for (const b of blocks)
                    b.item.x = Math.round(b.x);
                if (!animate)
                    Qt.callLater(() => content.animate = true);
            }

            onWidthChanged: requestLayout()
            Component.onCompleted: requestLayout()

            Row {
                id: leftRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: panel.cfg.spacing
                onWidthChanged: content.requestLayout()
                onVisibleChildrenChanged: content.requestLayout()
                Behavior on x {
                    enabled: content.animate
                    NumberAnimation {
                        duration: Theme.durNormal
                        easing.type: Easing.OutCubic
                    }
                }
                Repeater {
                    model: panel.flowing(panel.cfg.left)
                    BarItem {
                        bar: panel
                    }
                }
            }

            Row {
                id: centerRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: panel.cfg.spacing
                onWidthChanged: content.requestLayout()
                Behavior on x {
                    enabled: content.animate
                    NumberAnimation {
                        duration: Theme.durNormal
                        easing.type: Easing.OutCubic
                    }
                }
                Repeater {
                    model: panel.flowing(panel.cfg.center)
                    BarItem {
                        bar: panel
                    }
                }
            }

            Row {
                id: rightRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: panel.cfg.spacing
                onWidthChanged: content.requestLayout()
                Behavior on x {
                    enabled: content.animate
                    NumberAnimation {
                        duration: Theme.durNormal
                        easing.type: Easing.OutCubic
                    }
                }

                ConfigErrorIndicator {
                    anchors.verticalCenter: parent.verticalCenter
                }

                Repeater {
                    model: panel.flowing(panel.cfg.right)
                    BarItem {
                        bar: panel
                    }
                }
            }

            Repeater {
                id: anchoredRepeater
                model: panel.anchored
                onItemAdded: content.requestLayout()
                onItemRemoved: content.requestLayout()

                BarItem {
                    bar: panel
                    onWidthChanged: content.requestLayout()
                    onVisibleChanged: content.requestLayout()
                    Behavior on x {
                        enabled: content.animate
                        NumberAnimation {
                            duration: Theme.durNormal
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        }
    }
}
