import QtQuick
import QtQuick.Layouts
import qs.services
import qs.theme
import qs.components

// Displays: one tile per output, sized by resolution; click focuses it.
Section {
    id: root

    readonly property var outs: Displays.outputs
    readonly property real maxH: Math.max(1, ...outs.map(o => o.height / o.scale))

    title: "Displays"
    summary: outs.length === 0 ? "" : outs.length === 1 ? `${outs[0].name} · ${outs[0].width}×${outs[0].height}` : `${outs.length} displays`
    collapsed: Shell.isCollapsed("displays")
    onToggleRequested: Shell.toggleCollapsed("displays")
    shown: outs.length > 0

    RowLayout {
        Layout.fillWidth: true
        Layout.columnSpan: root.columns
        Layout.margins: 2
        Layout.bottomMargin: 4
        spacing: 8

        Repeater {
            model: root.outs
            delegate: Rectangle {
                id: mon
                required property var modelData
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignBottom
                implicitHeight: col.implicitHeight + 20
                radius: Theme.radiusSm + 3
                color: area.containsMouse ? Theme.hover : "transparent"
                border.width: 1
                border.color: modelData.focused ? Theme.accentLine : area.containsMouse ? Theme.textFaint : Theme.frameStrong

                Column {
                    id: col
                    x: 10
                    y: 10
                    width: parent.width - 20
                    spacing: 0
                    Rectangle {
                        width: parent.width
                        height: 30 + 34 * (mon.modelData.height / mon.modelData.scale) / root.maxH
                        radius: 5
                        gradient: Gradient {
                            GradientStop {
                                position: 0
                                color: Theme.surfaceHigh
                            }
                            GradientStop {
                                position: 1
                                color: Theme.surface
                            }
                        }
                    }
                    Item {
                        width: 1
                        height: 8
                    }
                    Text {
                        text: mon.modelData.name
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny + 1
                        font.weight: Font.Bold
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: `${mon.modelData.width}×${mon.modelData.height} · ${Math.round(mon.modelData.refresh)}Hz · ×${mon.modelData.scale}`
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny + 0.5
                    }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Displays.focus(mon.modelData.name)
                }
            }
        }
    }
}
