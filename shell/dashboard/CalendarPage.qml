import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.theme
import qs.components
import "../lib/strftime.js" as Strftime

// Calendar tab: weather, upcoming events and now playing on the left; the
// clock centred over a large month grid on the right. Click a day to see its events; "New event" adds one (.ics file).
// Event rows: left click edits, right click deletes (events from other
// calendar files are read-only).
Item {
    id: page

    property date selected: Calendar.today
    readonly property bool onToday: +selected === +Calendar.today
    readonly property var list: onToday ? Calendar.upcoming(20) : Calendar.on(selected)
    // the left column only shows when it has something; otherwise the clock
    // and month sit in the middle of the page
    readonly property bool hasEvents: list.length > 0
    readonly property bool showWeather: Weather.enabled && Weather.ready
    readonly property bool showMedia: Media.active && Config.data.dashboard?.calendar_media !== false
    readonly property bool leftShown: hasEvents || showWeather || showMedia

    // ------------------------------------------------------------ left: clock + events
    ColumnLayout {
        visible: page.leftShown
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: side.left
        anchors.margins: 22
        anchors.rightMargin: 20
        anchors.bottomMargin: 8
        spacing: 0

        // weather: now, then the next days (weather.enabled = false hides it)
        RowLayout {
            id: weatherRow
            visible: Weather.enabled && Weather.ready
            Layout.fillWidth: true
            Layout.topMargin: 4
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
                        text: Strftime.format("%a", modelData.date, ClockTools.locale)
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
            visible: page.hasEvents
            Layout.topMargin: weatherRow.visible ? 20 : 4
            Layout.bottomMargin: 6
            text: page.onToday ? "UPCOMING" : Strftime.format("%A %d %B", page.selected, ClockTools.locale).toUpperCase()
            color: Theme.textMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny + 0.5
            font.weight: Font.DemiBold
            font.letterSpacing: 1
        }

        Item {
            // keeps now playing at the bottom when there are no events
            visible: !page.hasEvents
            Layout.fillHeight: true
        }

        ListView {
            id: events
            visible: page.hasEvents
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
        x: page.leftShown ? page.width - width - 18 : Math.round((page.width - width) / 2)
        Behavior on x {
            NumberAnimation {
                duration: Theme.durSlow
                easing.type: Theme.easing
            }
        }
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 18
        anchors.bottomMargin: 8
        // the month takes most of the page
        width: Math.max(320, Math.round(page.width * 0.58))
        spacing: 6

        // clock, centred over the month
        Row {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 2
            spacing: 2
            Text {
                id: hhmm
                text: Qt.formatTime(ClockTools.now, "HH:mm")
                color: Theme.text
                font.family: Theme.fontClock
                font.pixelSize: 56
                font.weight: Font.Medium
                font.features: ({
                        "tnum": 1
                    })
            }
            Text {
                anchors.baseline: hhmm.baseline
                text: Qt.formatTime(ClockTools.now, ":ss")
                color: Theme.textFaint
                font.family: Theme.fontClock
                font.pixelSize: 22
                font.features: ({
                        "tnum": 1
                    })
            }
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 10
            text: Strftime.format("%A, %d %B %Y", ClockTools.now, ClockTools.locale)
            color: Theme.textMuted
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSize
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.leftMargin: 6
                text: Strftime.format("%B %Y", Calendar.view, ClockTools.locale)
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize + 2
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
                    font.pixelSize: Theme.fontSizeSmall
                }
            }
        }

        // the grid fills the height that's left: 6 rows of days
        Item {
            id: monthArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 6 * 34
            readonly property real cellH: Math.max(34, Math.min(height / 6, 64))
            readonly property real dot: Math.min(side.width / 7, cellH) - 6

            Grid {
                id: month
                width: parent.width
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
                        height: monthArea.cellH

                        Rectangle {
                            anchors.centerIn: parent
                            width: monthArea.dot
                            height: monthArea.dot
                            radius: width / 2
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
                            font.pixelSize: Theme.fontSize + 2
                            font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                            font.features: ({
                                    "tnum": 1
                                })
                        }
                        Rectangle {
                            visible: month.busy[Calendar.iso(cell.day)] === true
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Math.max(4, (monthArea.cellH - monthArea.dot) / 2 + 4)
                            width: 5
                            height: 5
                            radius: 2.5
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
        }

        // a framed button, so it reads as one
        Rectangle {
            id: newEvent
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 4
            implicitWidth: newRow.implicitWidth + 28
            implicitHeight: 34
            radius: height / 2
            color: newMouse.pressed ? Theme.pressed : newMouse.containsMouse ? Theme.accentSoft : "transparent"
            border.width: 1
            border.color: newMouse.containsMouse ? Theme.accentLine : Theme.frameStrong
            Behavior on color {
                ColorAnimation {
                    duration: Theme.durFast
                }
            }
            Row {
                id: newRow
                anchors.centerIn: parent
                spacing: 8
                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "add"
                    size: 17
                    color: Theme.primary
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `New event on ${Calendar.fmt(page.selected, "ddd d")}`
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize - 0.5
                }
            }
            MouseArea {
                id: newMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: editor.create(page.selected)
            }
            Tooltip {
                target: newEvent
                text: "Saved as an .ics file in your calendar folder"
                show: newMouse.containsMouse
            }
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
