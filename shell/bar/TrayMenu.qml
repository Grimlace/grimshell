import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// A tray app's menu, drawn in grimshell's style instead of the toolkit's.
// Drops down from the tray icon (Shell.origin); submenus open in place with a
// back row. Keys: ↑/↓ · Enter / → opens · ← / Backspace goes back · Esc closes.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property bool wanted: Shell.isOpen("traymenu", modelData)
    // frozen while closing so the card leaves the way it came
    property var origin: null
    property var item: null
    // submenu path: [{ handle, title }]
    property var stack: []
    property int current: -1
    readonly property real gap: Config.bar.margin + 8
    readonly property real barSpace: Config.bar.height + Config.bar.margin
    readonly property bool fromBottom: origin?.bottom ?? false

    onWantedChanged: if (wanted) {
        origin = Shell.origin;
        item = Shell.trayItem;
        stack = [];
        current = -1;
    }
    // the app went away
    onItemChanged: if (!item && wanted)
        Shell.close()

    // one opener per level: a submenu entry belongs to its parent menu, so the
    // parent has to stay open while the submenu shows
    QsMenuOpener {
        id: o0
        menu: win.item?.menu ?? null
    }
    QsMenuOpener {
        id: o1
        menu: win.stack[0]?.handle ?? null
    }
    QsMenuOpener {
        id: o2
        menu: win.stack[1]?.handle ?? null
    }
    QsMenuOpener {
        id: o3
        menu: win.stack[2]?.handle ?? null
    }
    readonly property var entries: [o0, o1, o2, o3][Math.min(stack.length, 3)].children?.values ?? []
    // some row has an icon / check: keep every label in one column
    readonly property bool leadColumn: entries.some(e => !e.isSeparator && (e.icon || e.buttonType !== 0))

    function activate(e) {
        if (!e || e.isSeparator || !e.enabled)
            return;
        if (e.hasChildren && stack.length < 3) {
            stack = stack.concat([{ handle: e, title: e.text }]);
            current = -1;
            return;
        }
        e.triggered();
        Shell.close();
    }
    function back() {
        if (stack.length === 0)
            return Shell.close();
        stack = stack.slice(0, -1);
        current = -1;
    }
    function move(d) {
        const n = entries.length;
        if (n === 0)
            return;
        let i = current;
        for (let k = 0; k < n; k++) {
            i = ((i < 0 && d < 0 ? 0 : i) + d + n) % n;
            const e = entries[i];
            if (e && !e.isSeparator && e.enabled) {
                current = i;
                return;
            }
        }
    }

    visible: wanted || card.opacity > 0.01
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "grimshell-traymenu"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: Shell.close()
    }

    readonly property real cardW: Math.min(Math.max(220, list.implicitWidth + 12), 420)
    readonly property real restX: origin ? Math.max(gap, Math.min(width - cardW - gap, origin.x + origin.w / 2 - cardW / 2)) : width - cardW - gap
    readonly property real restY: fromBottom ? height - barSpace - gap / 2 - card.height : barSpace + gap / 2

    // revealed by sliding out from under the bar
    Item {
        id: reveal
        x: win.restX - card.shadowMargin
        y: win.fromBottom ? win.restY - card.shadowMargin : win.restY
        width: card.width + card.shadowMargin * 2
        height: card.height + card.shadowMargin
        clip: true

        Surface {
            id: card
            width: win.cardW
            height: Math.min(list.implicitHeight + 12, win.height - win.barSpace - win.gap * 1.5)
            x: shadowMargin
            readonly property real hiddenY: win.fromBottom ? card.height + shadowMargin : -card.height - 4
            y: (win.fromBottom ? shadowMargin : 0) + (win.wanted ? 0 : hiddenY)
            opacity: win.wanted ? 1 : 0

            Behavior on y {
                NumberAnimation {
                    duration: Theme.durSlow
                    easing.type: win.wanted ? Theme.springEasing : Theme.easing
                    easing.overshoot: Theme.springOvershoot * 0.6
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durSlow
                    easing.type: Theme.easing
                }
            }
            Behavior on height {
                NumberAnimation {
                    duration: Theme.durFast
                    easing.type: Theme.easing
                }
            }

            MouseArea {
                anchors.fill: parent
            }

            Flickable {
                id: flick
                anchors.fill: parent
                anchors.margins: 6
                contentHeight: list.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                focus: win.wanted

                Keys.onEscapePressed: Shell.close()
                Keys.onUpPressed: win.move(-1)
                Keys.onDownPressed: win.move(1)
                Keys.onTabPressed: win.move(1)
                Keys.onBacktabPressed: win.move(-1)
                Keys.onLeftPressed: if (win.stack.length > 0)
                    win.back()
                Keys.onRightPressed: if (win.current >= 0 && win.entries[win.current]?.hasChildren)
                    win.activate(win.entries[win.current])
                Keys.onReturnPressed: win.activate(win.entries[win.current])
                Keys.onEnterPressed: win.activate(win.entries[win.current])
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Backspace && win.stack.length > 0) {
                        e.accepted = true;
                        win.back();
                    }
                }

                ColumnLayout {
                    id: list
                    width: flick.width
                    spacing: 1

                    // submenu: back row with its title
                    MenuRow {
                        visible: win.stack.length > 0
                        Layout.fillWidth: true
                        label: win.stack.length > 0 ? win.stack[win.stack.length - 1].title : ""
                        leading: "arrow_back"
                        bold: true
                        onPicked: win.back()
                    }
                    Rectangle {
                        visible: win.stack.length > 0
                        Layout.fillWidth: true
                        Layout.topMargin: 3
                        Layout.bottomMargin: 3
                        implicitHeight: 1
                        color: Theme.line
                    }

                    Repeater {
                        model: win.entries
                        delegate: Item {
                            id: slot
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitWidth: modelData.isSeparator ? 0 : row.implicitWidth
                            implicitHeight: modelData.isSeparator ? 7 : row.implicitHeight

                            Rectangle {
                                visible: slot.modelData.isSeparator
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                height: 1
                                color: Theme.line
                            }
                            MenuRow {
                                id: row
                                visible: !slot.modelData.isSeparator
                                anchors.left: parent.left
                                anchors.right: parent.right
                                entry: slot.modelData
                                label: (slot.modelData.text ?? "").replace(/_(?!_)/g, "").replace(/__/g, "_")
                                image: slot.modelData.icon ?? ""
                                lit: win.current === slot.index
                                onHovered: if (slot.modelData.enabled)
                                    win.current = slot.index
                                onPicked: win.activate(slot.modelData)
                            }
                        }
                    }

                    Text {
                        visible: win.entries.length === 0
                        Layout.margins: 10
                        text: "Empty menu"
                        color: Theme.textFaint
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSizeSmall
                    }
                }
            }
        }
    }

    component MenuRow: Item {
        id: mr
        property var entry: null
        property string label: ""
        property string image: ""
        property string leading: ""
        property bool bold: false
        property bool lit: false
        readonly property bool usable: entry ? entry.enabled : true
        // 0 none · 1 checkbox · 2 radio
        readonly property int kind: entry ? entry.buttonType : 0
        readonly property bool checked: entry ? entry.checkState === Qt.Checked : false
        signal picked
        signal hovered

        implicitHeight: 34
        implicitWidth: rowL.implicitWidth + 22

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusSm + 2
            color: mouse.pressed && mr.usable ? Theme.pressed : (mr.lit || mouse.containsMouse) && mr.usable ? Theme.hover : "transparent"
            Behavior on color {
                ColorAnimation {
                    duration: Theme.durFast
                }
            }
        }
        RowLayout {
            id: rowL
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 10
            opacity: mr.usable ? 1 : 0.4

            // check / radio state
            MaterialIcon {
                visible: mr.kind !== 0
                icon: mr.kind === 2 ? (mr.checked ? "radio_button_checked" : "radio_button_unchecked") : (mr.checked ? "check_box" : "check_box_outline_blank")
                size: 17
                filled: mr.checked
                color: mr.checked ? Theme.primary : Theme.textDim
            }
            MaterialIcon {
                visible: mr.leading !== ""
                icon: mr.leading
                size: 17
                color: Theme.textDim
            }
            ThemedIcon {
                visible: mr.image !== ""
                source: mr.image
                implicitSize: 16
            }
            Item {
                visible: win.leadColumn && mr.entry !== null && mr.kind === 0 && mr.image === ""
                implicitWidth: 17
            }
            Text {
                Layout.fillWidth: true
                text: mr.label
                elide: Text.ElideRight
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize
                font.weight: mr.bold ? Font.DemiBold : Font.Normal
            }
            MaterialIcon {
                visible: mr.entry?.hasChildren ?? false
                icon: "chevron_right"
                size: 17
                color: Theme.textDim
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: mr.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onContainsMouseChanged: if (containsMouse)
                mr.hovered()
            onClicked: if (mr.usable)
                mr.picked()
        }
    }
}
