import QtQuick
import QtQuick.Layouts
import qs.services
import qs.theme
import qs.components
import "../lib/strftime.js" as Strftime

// Clock tab: big time, world clocks, stopwatch and timer (they keep running
// with the dashboard closed; see services/ClockTools).
Item {
    id: page

    function isoWeek(d: date): int {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        const day = t.getUTCDay() || 7;
        t.setUTCDate(t.getUTCDate() + 4 - day);
        const y0 = new Date(Date.UTC(t.getUTCFullYear(), 0, 1));
        return Math.ceil(((t - y0) / 86400000 + 1) / 7);
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        anchors.topMargin: 16
        anchors.bottomMargin: 10
        spacing: 0

        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: 2
            Text {
                id: big
                text: Qt.formatTime(ClockTools.now, "HH:mm")
                color: Theme.text
                font.family: Theme.fontClock
                font.pixelSize: 72
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
            }
            Text {
                anchors.baseline: big.baseline
                text: Qt.formatTime(ClockTools.now, ":ss")
                color: Theme.textFaint
                font.family: Theme.fontClock
                font.pixelSize: 28
                font.features: ({ "tnum": 1 })
            }
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Strftime.format("%A, %d %B %Y", ClockTools.now, Config.clock.locale ?? "") + ` · week ${page.isoWeek(ClockTools.now)}`
            color: Theme.textMuted
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSize
        }

        // ---- world clocks
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 18
            spacing: 10
            visible: ClockTools.zones.length > 0
            Repeater {
                model: ClockTools.zones
                delegate: Rectangle {
                    id: zone
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 70
                    radius: Theme.radiusMd
                    color: Theme.card
                    border.width: 1
                    border.color: Theme.frame
                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: zone.modelData.name
                            color: Theme.textMuted
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontSizeTiny + 1
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatTime(ClockTools.inZone(zone.modelData.offset, ClockTools.now), "HH:mm")
                            color: Theme.text
                            font.family: Theme.fontClock
                            font.pixelSize: Theme.fontSize + 5
                            font.features: ({ "tnum": 1 })
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ClockTools.zoneDiff(zone.modelData.offset, ClockTools.now)
                            color: Theme.textFaint
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeTiny
                        }
                    }
                }
            }
        }

        // ---- stopwatch + timer
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 12
            spacing: 10

            Tool {
                title: "STOPWATCH"
                value: ClockTools.fmt(ClockTools.swElapsed, true)
                active: ClockTools.swRunning
                note: ClockTools.laps.length > 0 ? ClockTools.laps.slice(0, 3).map((l, i) => `lap ${ClockTools.laps.length - i}  ${ClockTools.fmt(l, true)}`).join("    ") : ""
                QuickTile {
                    implicitWidth: 92
                    implicitHeight: 30
                    icon: ClockTools.swRunning ? "pause" : "play_arrow"
                    label: ClockTools.swRunning ? "Pause" : (ClockTools.swBase > 0 ? "Resume" : "Start")
                    on: ClockTools.swRunning
                    onClicked: ClockTools.swToggle()
                }
                QuickTile {
                    implicitWidth: 74
                    implicitHeight: 30
                    icon: "flag"
                    label: "Lap"
                    visible: ClockTools.swRunning
                    onClicked: ClockTools.swLap()
                }
                QuickTile {
                    implicitWidth: 82
                    implicitHeight: 30
                    icon: "restart_alt"
                    label: "Reset"
                    visible: !ClockTools.swRunning && ClockTools.swBase > 0
                    onClicked: ClockTools.swReset()
                }
            }

            Tool {
                title: "TIMER"
                value: ClockTools.fmt(ClockTools.tmLeft, false)
                active: ClockTools.tmRunning
                progress: ClockTools.tmActive ? 1 - ClockTools.tmLeft / ClockTools.tmDuration : 0
                Repeater {
                    model: ClockTools.presets
                    delegate: QuickTile {
                        required property var modelData
                        implicitWidth: 50
                        implicitHeight: 30
                        label: `${modelData}m`
                        on: !ClockTools.tmActive && ClockTools.tmDuration === modelData * 60000
                        onClicked: ClockTools.tmSet(modelData)
                    }
                }
                QuickTile {
                    implicitWidth: 38
                    implicitHeight: 30
                    icon: ClockTools.tmRunning ? "pause" : "play_arrow"
                    on: ClockTools.tmRunning
                    onClicked: ClockTools.tmToggle()
                }
                QuickTile {
                    implicitWidth: 38
                    implicitHeight: 30
                    icon: "restart_alt"
                    visible: ClockTools.tmActive && !ClockTools.tmRunning
                    onClicked: ClockTools.tmReset()
                }
            }
        }
    }

    // a stopwatch/timer card: label · big value · buttons (children)
    component Tool: Rectangle {
        id: tool
        property string title
        property string value
        property string note
        property bool active
        property real progress: 0
        default property alias buttons: btns.data
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        radius: Theme.radiusMd
        color: Theme.card
        border.width: 1
        border.color: active ? Theme.accentLine : Theme.frame
        Behavior on border.color {
            ColorAnimation {
                duration: Theme.durNormal
            }
        }
        // timer progress along the bottom edge
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.margins: 1
            height: 2
            radius: 1
            width: (parent.width - 2) * tool.progress
            color: Theme.primary
            visible: tool.progress > 0
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 4
            Text {
                text: tool.title
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny + 0.5
                font.weight: Font.DemiBold
                font.letterSpacing: 1
            }
            Text {
                text: tool.value
                color: tool.active ? Theme.text : Theme.textDim
                font.family: Theme.fontClock
                font.pixelSize: 30
                font.features: ({ "tnum": 1 })
            }
            Text {
                Layout.fillWidth: true
                text: tool.note
                visible: text !== ""
                elide: Text.ElideRight
                color: Theme.textFaint
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
            }
            Item {
                Layout.fillHeight: true
            }
            Row {
                id: btns
                spacing: 6
            }
        }
    }
}
