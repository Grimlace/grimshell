import QtQuick
import QtQuick.Layouts
import qs.services
import qs.theme
import qs.components

// New / edit event, over the calendar page. Enter saves, Esc cancels.
Item {
    id: root

    property bool open: false
    property var editing: null // event being edited, or null for a new one
    property date day: new Date()
    property bool allDay: false
    property string repeat: "none"
    readonly property bool valid: title.text.trim() !== "" && (allDay || (parseTime(start.text) !== null && parseTime(end.text) !== null))

    visible: opacity > 0.01
    opacity: open ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.durNormal
        }
    }

    function pad(n) {
        return String(n).padStart(2, "0");
    }
    function hm(d: date): string {
        return `${pad(d.getHours())}:${pad(d.getMinutes())}`;
    }
    // "9", "930", "9:30", "21.05" -> [h, m]
    function parseTime(s: string): var {
        const m = s.trim().match(/^(\d{1,2})(?:[:.h ]?(\d{2}))?$/);
        if (!m)
            return null;
        const h = +m[1], mi = +(m[2] ?? 0);
        return h < 24 && mi < 60 ? [h, mi] : null;
    }

    function create(d: date) {
        editing = null;
        day = Calendar.dayOf(d);
        title.text = "";
        loc.text = "";
        allDay = false;
        repeat = "none";
        // next full hour today, else 09:00
        const now = new Date();
        const h = +day === +Calendar.today ? Math.min(23, now.getHours() + 1) : 9;
        start.text = `${pad(h)}:00`;
        end.text = `${pad(Math.min(23, h + 1))}:00`;
        show();
    }
    function edit(e) {
        editing = e;
        day = Calendar.dayOf(e.start);
        title.text = e.title;
        loc.text = e.location ?? "";
        allDay = e.all_day;
        repeat = "none"; // recurring events are re-saved with the rule chosen here
        start.text = hm(e.start);
        end.text = hm(e.end);
        show();
    }
    function focusStep(step: int) {
        const fields = (allDay ? [title, loc] : [title, start, end, loc]);
        const i = fields.findIndex(f => f.hasFocus);
        fields[(i + step + fields.length) % fields.length].forceActiveFocus();
    }
    function show() {
        open = true;
        title.forceActiveFocus();
    }
    function close() {
        open = false;
        root.parent.forceActiveFocus();
    }
    function save() {
        if (!valid)
            return;
        let s, e;
        if (allDay) {
            s = day;
            const len = editing?.all_day ? Math.max(1, Math.round((editing.end - editing.start) / 86400000)) : 1;
            e = Calendar.addDays(day, len);
        } else {
            const a = parseTime(start.text), b = parseTime(end.text);
            s = new Date(day.getFullYear(), day.getMonth(), day.getDate(), a[0], a[1]);
            e = new Date(day.getFullYear(), day.getMonth(), day.getDate(), b[0], b[1]);
            if (e < s) // ends after midnight
                e = Calendar.addDays(e, 1);
        }
        Calendar.save({
            uid: editing?.uid,
            title: title.text.trim(),
            location: loc.text.trim(),
            start: s,
            end: e,
            all_day: allDay,
            repeat: repeat
        });
        close();
    }

    // dim + swallow clicks
    Rectangle {
        anchors.fill: parent
        color: Theme.popup
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    FocusScope {
        anchors.centerIn: parent
        width: 380
        height: form.implicitHeight
        focus: root.open
        Keys.onEscapePressed: root.close()
        Keys.onReturnPressed: root.save()
        Keys.onEnterPressed: root.save()
        // keep ←/→ (tab switching) away from the dashboard while typing
        Keys.onLeftPressed: e => e.accepted = true
        Keys.onRightPressed: e => e.accepted = true
        Keys.onTabPressed: root.focusStep(1)
        Keys.onBacktabPressed: root.focusStep(-1)

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: form
            width: parent.width
            spacing: 10

            Text {
                text: (root.editing ? "Edit event · " : "New event · ") + Calendar.fmt(root.day, "dddd d MMMM")
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny + 1
                font.letterSpacing: 0.5
            }
            Field {
                id: title
                Layout.fillWidth: true
                placeholder: "Title"
                big: true
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Field {
                    id: start
                    Layout.preferredWidth: 74
                    placeholder: "09:00"
                    mono: true
                    enabled: !root.allDay
                    opacity: enabled ? 1 : 0.35
                    bad: !root.allDay && root.parseTime(text) === null
                }
                Text {
                    text: "–"
                    color: Theme.textMuted
                    opacity: root.allDay ? 0.35 : 1
                }
                Field {
                    id: end
                    Layout.preferredWidth: 74
                    placeholder: "10:00"
                    mono: true
                    enabled: !root.allDay
                    opacity: enabled ? 1 : 0.35
                    bad: !root.allDay && root.parseTime(text) === null
                }
                Item {
                    Layout.fillWidth: true
                }
                Text {
                    text: "All day"
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                }
                Toggle {
                    checked: root.allDay
                    onToggled: v => root.allDay = v
                }
            }
            Field {
                id: loc
                Layout.fillWidth: true
                placeholder: "Location (optional)"
            }
            Segmented {
                Layout.fillWidth: true
                implicitHeight: 30
                options: [
                    { key: "none", label: "Once" },
                    { key: "weekly", label: "Weekly" },
                    { key: "monthly", label: "Monthly" },
                    { key: "yearly", label: "Yearly" }
                ]
                current: root.repeat
                onPicked: k => root.repeat = k
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 8
                QuickTile {
                    visible: root.editing !== null
                    implicitWidth: 96
                    implicitHeight: 32
                    icon: "delete"
                    label: "Delete"
                    onClicked: {
                        Calendar.remove(root.editing.uid);
                        root.close();
                    }
                }
                Item {
                    Layout.fillWidth: true
                }
                QuickTile {
                    implicitWidth: 92
                    implicitHeight: 32
                    icon: "close"
                    label: "Cancel"
                    onClicked: root.close()
                }
                QuickTile {
                    implicitWidth: 86
                    implicitHeight: 32
                    icon: "check"
                    label: "Save"
                    on: root.valid
                    opacity: root.valid ? 1 : 0.5
                    onClicked: root.save()
                }
            }
        }
    }

    component Field: Rectangle {
        id: field
        property alias text: input.text
        property string placeholder
        property bool big: false
        property bool mono: false
        property bool bad: false
        readonly property bool hasFocus: input.activeFocus
        implicitHeight: big ? 40 : 32
        radius: Theme.radiusSm + 2
        color: Theme.surface
        border.width: 1
        border.color: bad && input.text !== "" ? Theme.error : input.activeFocus ? Theme.accentLine : Theme.frame
        function forceActiveFocus() {
            input.forceActiveFocus();
        }
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            selectionColor: Theme.accentSoft
            selectedTextColor: Theme.text
            font.family: field.mono ? Theme.fontMono : Theme.fontUi
            font.pixelSize: field.big ? Theme.fontSize + 2 : Theme.fontSize - 0.5
            clip: true
            enabled: field.enabled
            onActiveFocusChanged: if (activeFocus)
                selectAll()
            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: input.text === ""
                text: field.placeholder
                color: Theme.textFaint
                font: input.font
            }
        }
    }
}
