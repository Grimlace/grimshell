import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.theme
import qs.components
import "schema.js" as Schema
import "../lib/strftime.js" as Strftime

// One setting: label (+ help) on the left, its control on the right, or the
// control under the label for wide ones (lists, chips, the bar editor).
// A dot marks values set in settings.lua; ↺ puts the default back.
Item {
    id: row

    required property var field
    readonly property string path: field.path
    readonly property var val: {
        const v = Settings.value(path);
        return v === undefined || v === null ? (field.fallback ?? v) : v;
    }
    readonly property bool isSet: Settings.isSet(path)
    readonly property bool locked: Settings.isLocked(path)
    readonly property var opts: Schema.options(field, Settings.themes)
    readonly property bool wide: ["order", "strings", "keys", "outputs", "baritems", "set", "font", "colorref", "argv"].includes(field.type) || (field.type === "choice" && (opts.length > 4 || opts.some(o => String(o.label).length > 12)))

    function set(v) {
        Settings.set(path, v);
    }

    implicitHeight: layout.implicitHeight + 20
    opacity: locked ? 0.55 : 1

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 16
        anchors.rightMargin: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Item {
                    Layout.fillWidth: true
                    implicitHeight: labelText.implicitHeight
                    implicitWidth: 80
                    Text {
                        id: labelText
                        width: Math.min(implicitWidth, parent.width - 12)
                        elide: Text.ElideRight
                        text: row.field.label
                        color: Theme.text
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSize
                    }
                    Rectangle {
                        visible: row.isSet
                        x: labelText.width + 6
                        anchors.verticalCenter: labelText.verticalCenter
                        implicitWidth: 6
                        implicitHeight: 6
                        radius: 3
                        color: Theme.primary
                    }
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: row.locked ? "Set by init.lua — change it there" : (row.field.help ?? "")
                    color: row.locked ? Theme.warning : Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                    wrapMode: Text.Wrap
                }
            }
            IconButton {
                visible: row.isSet && !row.locked
                framed: false
                size: 26
                iconSize: 16
                icon: "restart_alt"
                tooltip: "Back to the default"
                onClicked: Settings.reset(row.path)
            }
            Loader {
                visible: !row.wide
                active: !row.wide
                enabled: !row.locked
                sourceComponent: row.controls[row.field.type] ?? null
            }
        }
        Loader {
            Layout.fillWidth: true
            visible: row.wide
            active: row.wide
            enabled: !row.locked
            sourceComponent: row.controls[row.field.type] ?? null
        }
    }

    readonly property var controls: ({
            toggle: toggleC,
            choice: choiceC,
            slider: sliderC,
            number: numberC,
            text: textC,
            strftime: strftimeC,
            color: colorC,
            path: pathC,
            font: fontC,
            order: orderC,
            set: setC,
            strings: stringsC,
            keys: keysC,
            outputs: outputsC,
            colorref: colorrefC,
            argv: argvC,
            baritems: barC
        })

    Component {
        id: toggleC
        Toggle {
            checked: row.val === true
            onToggled: v => row.set(v)
        }
    }

    Component {
        id: choiceC
        Item {
            implicitWidth: row.wide ? 0 : seg.implicitWidth
            implicitHeight: row.wide ? chips.implicitHeight : seg.implicitHeight
            Segmented {
                id: seg
                visible: !row.wide
                implicitWidth: Math.max(160, row.opts.length * 86)
                options: row.opts.map(o => ({ key: String(o.key), label: o.label }))
                current: String(row.val)
                onPicked: k => row.set(row.opts.find(o => String(o.key) === k).key)
            }
            Flow {
                id: chips
                visible: row.wide
                width: parent.width
                spacing: 6
                Repeater {
                    model: row.wide ? row.opts : []
                    delegate: Chip {
                        required property var modelData
                        text: modelData.label
                        on: String(row.val) === String(modelData.key)
                        onClicked: row.set(modelData.key)
                    }
                }
            }
        }
    }

    Component {
        id: sliderC
        RowLayout {
            spacing: 10
            readonly property real lo: row.field.min ?? 0
            readonly property real hi: row.field.max ?? 1
            readonly property real st: row.field.step ?? 0.01
            Slider {
                Layout.preferredWidth: 200
                value: ((Number(row.val) || 0) - parent.lo) / (parent.hi - parent.lo)
                highlight: true
                function snap(v) {
                    const x = parent.lo + v * (parent.hi - parent.lo);
                    return Math.round(Math.round(x / parent.st) * parent.st * 1e6) / 1e6;
                }
                onMoved: v => row.set(snap(v))
                onScrolled: d => row.set(Math.max(parent.lo, Math.min(parent.hi, Math.round(((Number(row.val) || 0) + d * parent.st) * 1e6) / 1e6)))
            }
            Text {
                Layout.preferredWidth: 58
                horizontalAlignment: Text.AlignRight
                text: {
                    const v = Number(row.val) || 0;
                    if (row.field.percent)
                        return `${Math.round(v * 100)}%`;
                    return `${Math.round(v * 100) / 100}${row.field.unit ? (row.field.unit === "×" ? "×" : " " + row.field.unit) : ""}`;
                }
                color: Theme.textDim
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }

    Component {
        id: numberC
        RowLayout {
            spacing: 4
            readonly property real st: row.field.step ?? 1
            function clamp(v) {
                return Math.max(row.field.min ?? -Infinity, Math.min(row.field.max ?? Infinity, v));
            }
            IconButton {
                framed: false
                size: 28
                icon: "remove"
                onClicked: row.set(parent.clamp((Number(row.val) || 0) - parent.st))
            }
            Input {
                Layout.preferredWidth: 80
                mono: true
                selectOnFocus: true
                value: row.val === null || row.val === undefined ? "" : String(row.val)
                placeholder: row.field.nullLabel ?? ""
                bad: text !== "" && isNaN(Number(text))
                onCommitted: t => {
                    if (t.trim() === "" && row.field.nullable)
                        return Settings.reset(row.path);
                    const n = Number(t);
                    if (!isNaN(n))
                        row.set(parent.clamp(n));
                }
            }
            IconButton {
                framed: false
                size: 28
                icon: "add"
                onClicked: row.set(parent.clamp((Number(row.val) || 0) + parent.st))
            }
            Text {
                visible: !!row.field.unit
                text: row.field.unit ?? ""
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }

    Component {
        id: textC
        Input {
            implicitWidth: 240
            mono: row.field.mono ?? false
            value: row.val ?? ""
            placeholder: row.field.placeholder ?? ""
            onCommitted: t => t.trim() === "" ? Settings.reset(row.path) : row.set(t.trim())
        }
    }

    Component {
        id: strftimeC
        ColumnLayout {
            spacing: 4
            Input {
                implicitWidth: 240
                mono: true
                value: row.val ?? ""
                onCommitted: t => t === "" ? Settings.reset(row.path) : row.set(t)
            }
            Text {
                text: Strftime.format(row.val ?? "", ClockTools.now, Config.clock.locale ?? "")
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
                Layout.leftMargin: 2
            }
        }
    }

    Component {
        id: colorC
        RowLayout {
            spacing: 8
            Rectangle {
                implicitWidth: 22
                implicitHeight: 22
                radius: 6
                visible: !!row.val
                color: row.val || "transparent"
                border.width: 1
                border.color: Theme.frame
            }
            Input {
                implicitWidth: 160
                mono: true
                value: row.val ?? ""
                placeholder: row.field.placeholder ?? "#rrggbb"
                bad: text !== "" && !/^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(text)
                onCommitted: t => t.trim() === "" ? Settings.reset(row.path) : (/^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(t.trim()) && row.set(t.trim()))
            }
        }
    }

    Component {
        id: pathC
        RowLayout {
            spacing: 6
            Input {
                id: pathInput
                implicitWidth: 240
                mono: true
                value: row.val ?? ""
                placeholder: row.field.placeholder ?? ""
                onCommitted: t => t.trim() === "" ? Settings.reset(row.path) : row.set(t.trim())
            }
            IconButton {
                size: 32
                icon: row.field.folder ? "folder_open" : "image"
                tooltip: "Browse"
                onClicked: picker.running = true
            }
            Process {
                id: picker
                command: ["zenity", "--file-selection", row.field.folder ? "--directory" : "--file-filter=Images | *.png *.jpg *.jpeg *.webp *.gif *.bmp", "--title=" + row.field.label]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const p = text.trim();
                        if (p)
                            row.set(p.replace(Quickshell.env("HOME") ?? "\u0000", "~"));
                    }
                }
            }
        }
    }

    Component {
        id: fontC
        ColumnLayout {
            spacing: 6
            readonly property var all: Qt.fontFamilies()
            Input {
                id: fontInput
                Layout.preferredWidth: 280
                value: row.val ?? ""
                placeholder: "font family"
                onCommitted: t => t.trim() === "" ? Settings.reset(row.path) : row.set(t.trim())
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                visible: fontInput.editing
                Repeater {
                    model: {
                        const q = fontInput.text.trim().toLowerCase();
                        return parent.parent.all.filter(f => !q || f.toLowerCase().includes(q)).slice(0, 14);
                    }
                    delegate: Chip {
                        required property string modelData
                        text: modelData
                        fontFamily: modelData
                        on: modelData === row.val
                        onClicked: row.set(modelData)
                    }
                }
            }
            Text {
                text: "The quick brown fox · 0123456789"
                color: Theme.textDim
                font.family: row.val || Theme.fontUi
                font.pixelSize: Theme.fontSize + 1
            }
        }
    }

    // enabled options in order (toggle, ↑ ↓), then the rest
    Component {
        id: orderC
        ColumnLayout {
            spacing: 2
            readonly property var cur: Array.isArray(row.val) ? row.val : []
            readonly property var rows: cur.filter(k => row.opts.some(o => o.key === k)).map(k => ({ key: k, on: true })).concat(row.opts.filter(o => !cur.includes(o.key)).map(o => ({ key: o.key, on: false })))
            Repeater {
                model: parent.rows
                delegate: RowLayout {
                    id: orow
                    required property var modelData
                    required property int index
                    readonly property var list: parent.cur
                    Layout.fillWidth: true
                    spacing: 8
                    Toggle {
                        checked: orow.modelData.on
                        onToggled: v => row.set(v ? orow.list.concat([orow.modelData.key]) : orow.list.filter(k => k !== orow.modelData.key))
                    }
                    Text {
                        Layout.fillWidth: true
                        text: row.opts.find(o => o.key === orow.modelData.key)?.label ?? orow.modelData.key
                        color: orow.modelData.on ? Theme.text : Theme.textMuted
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSize - 0.5
                    }
                    IconButton {
                        framed: false
                        size: 24
                        iconSize: 16
                        icon: "keyboard_arrow_up"
                        visible: orow.modelData.on
                        enabled: orow.index > 0
                        opacity: enabled ? 1 : 0.3
                        onClicked: {
                            const l = orow.list.slice(), i = l.indexOf(orow.modelData.key);
                            [l[i - 1], l[i]] = [l[i], l[i - 1]];
                            row.set(l);
                        }
                    }
                    IconButton {
                        framed: false
                        size: 24
                        iconSize: 16
                        icon: "keyboard_arrow_down"
                        visible: orow.modelData.on
                        enabled: orow.index < orow.list.length - 1
                        opacity: enabled ? 1 : 0.3
                        onClicked: {
                            const l = orow.list.slice(), i = l.indexOf(orow.modelData.key);
                            [l[i + 1], l[i]] = [l[i], l[i + 1]];
                            row.set(l);
                        }
                    }
                }
            }
        }
    }

    Component {
        id: setC
        Flow {
            spacing: 6
            readonly property var cur: Array.isArray(row.val) ? row.val : []
            Repeater {
                model: row.opts
                delegate: Chip {
                    required property var modelData
                    readonly property var cur: parent.cur
                    text: modelData.label
                    on: cur.includes(modelData.key)
                    check: true
                    // keep the options' order
                    onClicked: row.set(row.opts.map(o => o.key).filter(k => k === modelData.key ? !on : cur.includes(k)))
                }
            }
        }
    }

    Component {
        id: stringsC
        ColumnLayout {
            spacing: 4
            readonly property var cur: Array.isArray(row.val) ? row.val : []
            function parse(t) {
                return row.field.numbers ? Number(t) : t;
            }
            Repeater {
                model: parent.cur
                delegate: RowLayout {
                    id: srow
                    required property var modelData
                    required property int index
                    readonly property var list: parent.cur
                    spacing: 6
                    Input {
                        Layout.preferredWidth: 260
                        mono: true
                        value: String(srow.modelData)
                        onCommitted: t => {
                            const l = srow.list.slice();
                            if (t.trim() === "")
                                l.splice(srow.index, 1);
                            else
                                l[srow.index] = srow.parent.parse(t.trim());
                            row.set(l);
                        }
                    }
                    IconButton {
                        framed: false
                        size: 26
                        iconSize: 16
                        icon: "close"
                        onClicked: row.set(srow.list.filter((_, i) => i !== srow.index))
                    }
                }
            }
            Input {
                Layout.preferredWidth: 260
                mono: true
                placeholder: "+ " + (row.field.placeholder ?? "add")
                onCommitted: t => {
                    if (t.trim() === "" || (row.field.numbers && isNaN(Number(t))))
                        return;
                    row.set(parent.cur.concat([parent.parse(t.trim())]));
                    clear();
                }
            }
        }
    }

    Component {
        id: keysC
        Flow {
            spacing: 14
            readonly property var cur: row.val && typeof row.val === "object" ? row.val : ({})
            Repeater {
                model: row.opts
                delegate: Row {
                    required property var modelData
                    readonly property var cur: parent.cur
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: Theme.textDim
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSizeSmall
                    }
                    Input {
                        implicitWidth: 38
                        mono: true
                        selectOnFocus: true
                        value: cur[modelData.key] ?? ""
                        onCommitted: t => row.set(Object.assign({}, cur, { [modelData.key]: t.trim().slice(0, 1).toLowerCase() }))
                    }
                }
            }
        }
    }

    // a command, typed like in a shell ("kitty hx {path}"); stored as an argv
    // list. Empty = the default.
    Component {
        id: argvC
        Input {
            implicitWidth: 300
            mono: true
            function quote(a): string {
                a = String(a);
                return /[\s"']/.test(a) ? `"${a.replace(/"/g, '\\"')}"` : a;
            }
            function split(s: string): var {
                const out = [];
                const re = /"((?:[^"\\]|\\.)*)"|'([^']*)'|(\S+)/g;
                let m;
                while ((m = re.exec(s)) !== null)
                    out.push(m[1] !== undefined ? m[1].replace(/\\"/g, '"') : m[2] !== undefined ? m[2] : m[3]);
                return out;
            }
            value: Array.isArray(row.val) ? row.val.map(quote).join(" ") : (row.val && row.val !== "default" ? String(row.val) : "")
            placeholder: row.field.placeholder ?? "default"
            onCommitted: t => t.trim() === "" ? Settings.reset(row.path) : row.set(split(t.trim()))
        }
    }

    // a theme role (follows the theme / matugen) or your own #hex
    Component {
        id: colorrefC
        Flow {
            id: refFlow
            spacing: 6
            readonly property string cur: row.val ?? ""
            readonly property var roles: row.field.roles ?? ["primary", "secondary", "tertiary", "outline", "outlineVariant", "surfaceHigh", "text", "error", "warning", "success"]
            Chip {
                visible: row.field.nullable === true
                text: row.field.nullLabel ?? "None"
                check: true
                on: refFlow.cur === ""
                onClicked: Settings.reset(row.path)
            }
            Repeater {
                model: refFlow.roles
                delegate: Rectangle {
                    id: sw
                    required property string modelData
                    readonly property bool sel: refFlow.cur === modelData
                    width: 26
                    height: 26
                    radius: 13
                    color: Theme.resolve(modelData)
                    border.width: sel ? 2 : 1
                    border.color: sel ? Theme.text : Theme.frame
                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: sw.sel
                        icon: "check"
                        size: 14
                        color: Theme.background
                    }
                    MouseArea {
                        id: swMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: row.set(sw.modelData)
                    }
                    Tooltip {
                        target: sw
                        text: sw.modelData
                        show: swMouse.containsMouse
                    }
                }
            }
            Rectangle {
                visible: refFlow.cur.startsWith("#")
                width: 26
                height: 26
                radius: 13
                color: refFlow.cur.startsWith("#") ? refFlow.cur : "transparent"
                border.width: 2
                border.color: Theme.text
            }
            Input {
                implicitWidth: 110
                mono: true
                value: refFlow.cur.startsWith("#") ? refFlow.cur : ""
                placeholder: "#rrggbb"
                bad: text !== "" && !/^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(text)
                onCommitted: t => {
                    if (/^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(t.trim()))
                        row.set(t.trim());
                }
            }
        }
    }

    // one path per connected monitor (empty = the shared wallpaper)
    Component {
        id: outputsC
        ColumnLayout {
            spacing: 6
            readonly property var cur: row.val && typeof row.val === "object" ? row.val : ({})
            Repeater {
                model: Quickshell.screens.map(s => s.name).concat(Object.keys(parent.cur).filter(k => !Quickshell.screens.some(s => s.name === k)))
                delegate: RowLayout {
                    required property string modelData
                    readonly property var cur: parent.cur
                    Layout.fillWidth: true
                    spacing: 10
                    Text {
                        Layout.preferredWidth: 90
                        text: modelData
                        elide: Text.ElideRight
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                    }
                    Input {
                        Layout.fillWidth: true
                        mono: true
                        value: cur[modelData] ?? ""
                        placeholder: "shared wallpaper"
                        onCommitted: t => {
                            const o = Object.assign({}, cur);
                            if (t.trim() === "")
                                delete o[modelData];
                            else
                                o[modelData] = t.trim();
                            row.set(o);
                        }
                    }
                }
            }
        }
    }

    Component {
        id: barC
        BarEditor {}
    }
}
