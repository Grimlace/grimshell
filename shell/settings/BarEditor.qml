import QtQuick
import QtQuick.Layouts
import qs.services
import qs.theme
import qs.components
import "../lib/strftime.js" as Strftime

// Bar items: three columns (left / center / right). Each item can move up and
// down, to the next column, be removed, or pinned at a % of the bar width;
// click one for its own options. "+" adds any item not in the bar yet.
ColumnLayout {
    id: root

    spacing: 12

    readonly property var known: ({
            workspaces: { label: "Workspaces", icon: "view_week" },
            window_title: { label: "Window title", icon: "title" },
            clock: { label: "Clock", icon: "schedule" },
            tray: { label: "Tray", icon: "apps" },
            status: { label: "Status", icon: "sensors" },
            audio: { label: "Volume", icon: "volume_up" },
            network: { label: "Network", icon: "wifi" },
            bluetooth: { label: "Bluetooth", icon: "bluetooth" },
            battery: { label: "Battery", icon: "battery_full" },
            notifications: { label: "Notifications", icon: "notifications" },
            launcher: { label: "Launcher", icon: "apps" },
            weather: { label: "Weather", icon: "partly_cloudy_day" },
            clipboard: { label: "Clipboard", icon: "content_paste" },
            keyboard: { label: "Keyboard layout", icon: "keyboard" },
            privacy: { label: "Privacy (mic, camera, screen)", icon: "privacy_tip" },
            power: { label: "Power", icon: "power_settings_new" }
        })
    readonly property var sides: ["left", "center", "right"]
    function info(id: string): var {
        return known[id] ?? { label: Config.widgets[id] !== undefined ? `${id} (Lua)` : id, icon: "code" };
    }
    // items as { id, …options }
    function items(side: string): var {
        return (Settings.value("bar." + side) ?? []).map(it => typeof it === "string" ? { id: it } : it);
    }
    readonly property var used: sides.reduce((a, s) => a.concat(items(s).map(i => i.id)), [])
    readonly property var available: Object.keys(known).concat(Object.keys(Config.widgets)).filter(id => !used.includes(id))

    // a plain id when there are no options, like you'd write it by hand
    function compact(list) {
        return list.map(it => Object.keys(it).length === 1 ? it.id : it);
    }
    function write(side: string, list) {
        Settings.set("bar." + side, compact(list));
    }

    property string selSide: ""
    property int selIndex: -1
    readonly property var selected: selSide ? (items(selSide)[selIndex] ?? null) : null
    function select(side, i) {
        if (selSide === side && selIndex === i) {
            selSide = "";
            selIndex = -1;
        } else {
            selSide = side;
            selIndex = i;
        }
    }
    function moveTo(side, i, dir) {
        const l = items(side), it = l[i];
        const t = i + dir;
        if (t >= 0 && t < l.length) {
            [l[i], l[t]] = [l[t], l[i]];
            write(side, l);
            if (selSide === side && selIndex === i)
                selIndex = t;
            return;
        }
    }
    function toSide(side, i, dir) {
        const k = sides.indexOf(side) + dir;
        if (k < 0 || k > 2)
            return;
        const from = items(side), to = items(sides[k]);
        const [it] = from.splice(i, 1);
        if (dir > 0)
            to.unshift(it);
        else
            to.push(it);
        write(side, from);
        write(sides[k], to);
        selSide = sides[k];
        selIndex = dir > 0 ? 0 : to.length - 1;
    }
    function removeAt(side, i) {
        const l = items(side);
        l.splice(i, 1);
        write(side, l);
        selSide = "";
        selIndex = -1;
    }
    function setOption(key: string, v) {
        const l = items(selSide);
        const it = Object.assign({}, l[selIndex]);
        if (v === null || v === undefined || v === "")
            delete it[key];
        else
            it[key] = v;
        l[selIndex] = it;
        write(selSide, l);
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Repeater {
            model: root.sides
            delegate: Rectangle {
                id: col
                required property string modelData
                readonly property var list: root.items(modelData)
                property bool adding: false
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                implicitHeight: colBody.implicitHeight + 16
                radius: Theme.radiusMd
                color: Theme.surface
                border.width: 1
                border.color: Theme.frame

                ColumnLayout {
                    id: colBody
                    x: 8
                    y: 8
                    width: parent.width - 16
                    spacing: 3

                    Text {
                        visible: Config.isLocked("bar." + col.modelData)
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        wrapMode: Text.Wrap
                        text: "init.lua also changes this column"
                        color: Theme.warning
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSizeTiny + 1
                    }
                    Text {
                        Layout.leftMargin: 4
                        Layout.bottomMargin: 4
                        text: col.modelData.toUpperCase()
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny + 0.5
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1
                    }

                    Repeater {
                        model: col.list
                        delegate: Rectangle {
                            id: item
                            required property var modelData
                            required property int index
                            readonly property bool sel: root.selSide === col.modelData && root.selIndex === index
                            readonly property var inf: root.info(modelData.id)
                            Layout.fillWidth: true
                            implicitHeight: sel ? 62 : 34
                            radius: Theme.radiusSm + 1
                            color: sel ? Theme.accentSoft : itemMouse.containsMouse ? Theme.hover : "transparent"
                            border.width: sel ? 1 : 0
                            border.color: Theme.accentLine

                            MouseArea {
                                id: itemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.select(col.modelData, item.index)
                            }
                            RowLayout {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 34
                                anchors.leftMargin: 8
                                anchors.rightMargin: 6
                                spacing: 6
                                MaterialIcon {
                                    icon: item.inf.icon
                                    size: 16
                                    color: Theme.ink
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: item.inf.label + (typeof item.modelData.at === "number" ? `  @${item.modelData.at}%` : "")
                                    elide: Text.ElideRight
                                    color: Theme.text
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontSize - 1
                                }
                            }
                            // selected: move ← ↑ ↓ → and remove, on a second line
                            Row {
                                    visible: item.sel
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 4
                                    Repeater {
                                        model: [
                                            { icon: "chevron_left", ok: col.modelData !== "left", act: () => root.toSide(col.modelData, item.index, -1) },
                                            { icon: "keyboard_arrow_up", ok: item.index > 0, act: () => root.moveTo(col.modelData, item.index, -1) },
                                            { icon: "keyboard_arrow_down", ok: item.index < col.list.length - 1, act: () => root.moveTo(col.modelData, item.index, 1) },
                                            { icon: "chevron_right", ok: col.modelData !== "right", act: () => root.toSide(col.modelData, item.index, 1) },
                                            { icon: "close", ok: true, act: () => root.removeAt(col.modelData, item.index) }
                                        ]
                                        delegate: IconButton {
                                            required property var modelData
                                            framed: false
                                            size: 22
                                            iconSize: 15
                                            icon: modelData.icon
                                            enabled: modelData.ok
                                            opacity: enabled ? 1 : 0.25
                                            onClicked: modelData.act()
                                        }
                                    }
                                }
                        }
                    }

                    Text {
                        visible: col.list.length === 0
                        Layout.leftMargin: 6
                        text: "empty"
                        color: Theme.textFaint
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSizeSmall
                    }

                    // add
                    Chip {
                        Layout.topMargin: 4
                        visible: root.available.length > 0
                        icon: col.adding ? "close" : "add"
                        text: col.adding ? "Cancel" : "Add"
                        onClicked: col.adding = !col.adding
                    }
                    Flow {
                        Layout.fillWidth: true
                        visible: col.adding
                        spacing: 4
                        Repeater {
                            model: col.adding ? root.available : []
                            delegate: Chip {
                                required property string modelData
                                icon: root.info(modelData).icon
                                text: root.info(modelData).label
                                onClicked: {
                                    root.write(col.modelData, col.list.concat([{ id: modelData }]));
                                    col.adding = false;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // options of the selected item
    Rectangle {
        Layout.fillWidth: true
        visible: root.selected !== null
        implicitHeight: opts.implicitHeight + 24
        radius: Theme.radiusMd
        color: Theme.card
        border.width: 1
        border.color: Theme.frame

        ColumnLayout {
            id: opts
            x: 14
            y: 12
            width: parent.width - 28
            spacing: 10

            Text {
                text: root.selected ? root.info(root.selected.id).label : ""
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize
                font.weight: Font.DemiBold
            }

            // pin at a % of the bar width
            RowLayout {
                spacing: 10
                Toggle {
                    checked: typeof root.selected?.at === "number"
                    onToggled: v => root.setOption("at", v ? 50 : null)
                }
                Text {
                    text: "Pin at a position"
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize - 0.5
                }
                Slider {
                    Layout.preferredWidth: 220
                    visible: typeof root.selected?.at === "number"
                    value: (root.selected?.at ?? 50) / 100
                    highlight: true
                    onMoved: v => root.setOption("at", Math.round(v * 100))
                }
                Text {
                    visible: typeof root.selected?.at === "number"
                    text: `${root.selected?.at ?? 0}% of the bar width`
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                }
            }

            // clock: own format (else the Clock widget setting)
            RowLayout {
                visible: root.selected?.id === "clock"
                spacing: 10
                Text {
                    text: "Format"
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize - 0.5
                }
                Input {
                    implicitWidth: 220
                    mono: true
                    value: root.selected?.format ?? ""
                    placeholder: Config.clock.format ?? ""
                    onCommitted: t => root.setOption("format", t)
                }
                Text {
                    text: Strftime.format(root.selected?.format || Config.clock.format || "", ClockTools.now, Config.clock.locale ?? "")
                    color: Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                }
            }

            // status: which indicators
            RowLayout {
                visible: root.selected?.id === "status"
                spacing: 6
                readonly property var parts: root.selected?.parts ?? ["network", "bluetooth", "audio", "battery"]
                Text {
                    text: "Shows"
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize - 0.5
                    Layout.rightMargin: 4
                }
                Repeater {
                    model: ["network", "bluetooth", "audio", "battery"]
                    delegate: Chip {
                        required property string modelData
                        readonly property var parts: parent.parts
                        text: root.info(modelData).label
                        icon: root.info(modelData).icon
                        on: parts.includes(modelData)
                        onClicked: root.setOption("parts", ["network", "bluetooth", "audio", "battery"].filter(p => p === modelData ? !on : parts.includes(p)))
                    }
                }
                Chip {
                    text: "Battery %"
                    check: true
                    on: root.selected?.battery_text !== false
                    onClicked: root.setOption("battery_text", on ? false : null)
                }
            }

            // weather: condition next to the temperature
            RowLayout {
                visible: root.selected?.id === "weather"
                spacing: 10
                Toggle {
                    checked: root.selected?.show_text === true
                    onToggled: v => root.setOption("show_text", v ? true : null)
                }
                Text {
                    text: "Show the condition (\"Rain\") next to the temperature"
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize - 0.5
                }
            }

            Text {
                visible: !["clock", "status", "weather"].includes(root.selected?.id ?? "")
                text: "No other options. Widget-wide settings are under Bar widgets."
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
}
