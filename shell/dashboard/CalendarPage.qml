import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.theme
import qs.components
import "../lib/strftime.js" as Strftime

// Calendar tab: big clock + upcoming events on the left, month grid on the
// right. Click a day to see its events; "New event" adds one (.ics file).
// Event rows: left click edits, right click deletes (events from other
// calendar files are read-only).
Item {
    id: page

    property date selected: Calendar.today
    readonly property bool onToday: +selected === +Calendar.today
    readonly property var list: onToday ? Calendar.upcoming(20) : Calendar.on(selected)

    // ------------------------------------------------------------ left: clock + events
    ColumnLayout {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: side.left
        anchors.margins: 22
        anchors.rightMargin: 20
        anchors.bottomMargin: 8
        spacing: 0

        Row {
            spacing: 2
            Text {
                text: Qt.formatTime(ClockTools.now, "HH:mm")
                color: Theme.text
                font.family: Theme.fontClock
                font.pixelSize: 52
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
            }
            Text {
                anchors.baseline: parent.children[0].baseline
                text: Qt.formatTime(ClockTools.now, ":ss")
                color: Theme.textFaint
                font.family: Theme.fontClock
                font.pixelSize: 22
                font.features: ({ "tnum": 1 })
            }
        }
        Text {
            text: Strftime.format("%A, %d %B %Y", ClockTools.now, Config.clock.locale ?? "")
            color: Theme.textMuted
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSize
        }

        // weather: now, then the next days (weather.enabled = false hides it)
        RowLayout {
            id: weatherRow
            visible: Weather.enabled && Weather.ready
            Layout.fillWidth: true
            Layout.topMargin: 12
            spacing: 8
            Component.onCompleted: Weather.users++
            Component.onDestruction: Weather.users--

            MaterialIcon {
                icon: Weather.icon
                size: 26
                color: Theme.primary
            }
            ColumnLayout {
                spacing: 0
                Text {
                    text: `${Weather.deg(Weather.temp)}  ${Weather.text}`
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize
                    font.weight: Font.DemiBold
                }
                Text {
                    text: [Weather.place, `feels ${Weather.deg(Weather.feels)}`].filter(s => s).join(" · ")
                    color: Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                }
            }
            Item {
                Layout.fillWidth: true
            }
            Repeater {
                model: Weather.days.slice(1, 5)
                delegate: ColumnLayout {
                    required property var modelData
                    spacing: 0
                    Layout.leftMargin: 4
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Strftime.format("%a", modelData.date, Config.clock.locale ?? "")
                        color: Theme.textFaint
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny + 0.5
                    }
                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        icon: Weather.iconFor(modelData.code, true)
                        size: 17
                        color: Theme.ink
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: `${Math.round(modelData.max)}°/${Math.round(modelData.min)}°`
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny + 0.5
                    }
                }
            }
        }

        Text {
            Layout.topMargin: 20
            Layout.bottomMargin: 6
            text: page.onToday ? "UPCOMING" : Strftime.format("%A %d %B", page.selected, Config.clock.locale ?? "").toUpperCase()
            color: Theme.textMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny + 0.5
            font.weight: Font.DemiBold
            font.letterSpacing: 1
        }

        ListView {
            id: events
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 2
            model: page.list
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: ev
                required property var modelData
                required property int index
                width: events.width
                height: 44

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusSm + 1
                    color: evMouse.containsMouse ? Theme.hover : "transparent"
                }
                Rectangle {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: 26
                    radius: 1.5
                    color: ev.index === 0 && page.onToday ? Theme.primary : Theme.outline
                }
                Column {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 28
                    spacing: 1
                    Text {
                        width: parent.width
                        text: ev.modelData.title || "(no title)"
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSize - 0.5
                    }
                    Text {
                        width: parent.width
                        text: Calendar.when(ev.modelData) + (ev.modelData.recurring ? "  ↻" : "") + (ev.modelData.location ? ` · ${ev.modelData.location}` : "")
                        elide: Text.ElideRight
                        color: Theme.textMuted
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSizeTiny + 1
                    }
                }
                MouseArea {
                    id: evMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: ev.modelData.editable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: e => {
                        if (!ev.modelData.editable)
                            return;
                        if (e.button === Qt.RightButton)
                            Calendar.remove(ev.modelData.uid);
                        else
                            editor.edit(ev.modelData);
                    }
                }
                Tooltip {
                    target: ev
                    text: ev.modelData.editable ? "Left: edit · Right: delete" : "From another calendar file (read-only)"
                    show: evMouse.containsMouse
                }
            }

            Text {
                visible: events.count === 0
                y: 8
                x: 8
                text: page.onToday ? "Nothing coming up" : "Nothing this day"
                color: Theme.textFaint
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }
        }

        // now playing + its volume (dashboard.calendar_media = false hides it)
        MediaCard {
            visible: Media.active && Config.data.dashboard?.calendar_media !== false
            Layout.fillWidth: true
            Layout.topMargin: 8
        }
        RowLayout {
            visible: Media.active && Media.hasVolume && Config.data.dashboard?.calendar_media !== false
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.leftMargin: 10
            Layout.rightMargin: 8
            spacing: 10
            MaterialIcon {
                icon: Media.stream?.audio?.muted ? "volume_off" : "volume_up"
                size: 17
                color: Media.stream?.audio?.muted ? Theme.error : Theme.ink
                MouseArea {
                    anchors.fill: parent
                    enabled: Media.stream !== null
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Audio.toggleNodeMute(Media.stream)
                }
            }
            Slider {
                Layout.fillWidth: true
                value: Media.volume / Math.max(1, Audio.maxVolume)
                muted: Media.stream?.audio?.muted ?? false
                onMoved: v => Media.setVolume(v * Math.max(1, Audio.maxVolume))
                onScrolled: d => Media.setVolume(Media.volume + d * Audio.step)
            }
            Text {
                Layout.preferredWidth: 26
                horizontalAlignment: Text.AlignRight
                text: Math.round(Media.volume * 100)
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny + 1
            }
        }
    }

    // ------------------------------------------------------------ right: month
    ColumnLayout {
        id: side
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 18
        anchors.bottomMargin: 8
        width: 296
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.leftMargin: 6
                text: Strftime.format("%B %Y", Calendar.view, Config.clock.locale ?? "")
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize
                font.weight: Font.DemiBold
            }
            Item {
                Layout.fillWidth: true
            }
            IconButton {
                framed: false
                size: 28
                icon: "chevron_left"
                onClicked: Calendar.view = new Date(Calendar.view.getFullYear(), Calendar.view.getMonth() - 1, 1)
            }
            IconButton {
                framed: false
                size: 28
                icon: "chevron_right"
                onClicked: Calendar.view = new Date(Calendar.view.getFullYear(), Calendar.view.getMonth() + 1, 1)
            }
        }

        // weekday initials
        Row {
            Layout.fillWidth: true
            Repeater {
                model: 7
                Text {
                    required property int index
                    width: side.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    // 2024-01-07 is a Sunday
                    text: Calendar.fmt(new Date(2024, 0, 7 + (index + Calendar.weekStart) % 7), "ddd").slice(0, 2)
                    color: Theme.textFaint
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny + 0.5
                }
            }
        }

        Grid {
            id: month
            Layout.fillWidth: true
            columns: 7
            readonly property date first: {
                const v = Calendar.view;
                const lead = (v.getDay() - Calendar.weekStart + 7) % 7;
                return Calendar.addDays(v, -lead);
            }
            // which days have something (one pass over the loaded events)
            readonly property var busy: {
                const set = {};
                for (const e of Calendar.events) {
                    let d = Calendar.dayOf(e.start);
                    const last = e.all_day ? Calendar.addDays(e.end, -1) : e.end;
                    for (let i = 0; i < 62 && d <= last; i++, d = Calendar.addDays(d, 1))
                        set[Calendar.iso(d)] = true;
                }
                return set;
            }
            Repeater {
                model: 42
                delegate: Item {
                    id: cell
                    required property int index
                    readonly property date day: Calendar.addDays(month.first, index)
                    readonly property bool inMonth: day.getMonth() === Calendar.view.getMonth()
                    readonly property bool isToday: +day === +Calendar.today
                    readonly property bool isSel: +day === +page.selected
                    width: side.width / 7
                    height: 34

                    Rectangle {
                        anchors.centerIn: parent
                        width: 30
                        height: 30
                        radius: 15
                        color: cell.isSel ? Theme.primary : dayMouse.containsMouse ? Theme.hover : "transparent"
                        border.width: cell.isToday && !cell.isSel ? 1 : 0
                        border.color: Theme.accentLine
                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durFast
                            }
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -1
                        text: cell.day.getDate()
                        color: cell.isSel ? Theme.onPrimary : cell.inMonth ? Theme.text : Theme.textFaint
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                        font.features: ({ "tnum": 1 })
                    }
                    Rectangle {
                        visible: month.busy[Calendar.iso(cell.day)] === true
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        width: 4
                        height: 4
                        radius: 2
                        color: cell.isSel ? Theme.onPrimary : Theme.primary
                    }
                    MouseArea {
                        id: dayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            page.selected = cell.day;
                            if (!cell.inMonth)
                                Calendar.view = new Date(cell.day.getFullYear(), cell.day.getMonth(), 1);
                        }
                        onDoubleClicked: editor.create(cell.day)
                    }
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }

        ListRow {
            Layout.fillWidth: true
            icon: "add"
            title: `New event on ${Calendar.fmt(page.selected, "ddd d")}`
            meta: ".ics"
            onClicked: editor.create(page.selected)
        }
    }

    // reset to today whenever the dashboard opens on this page
    Connections {
        target: Calendar
        function onTodayChanged() {
            page.selected = Calendar.today;
        }
    }

    EventEditor {
        id: editor
        anchors.fill: parent
    }
}
