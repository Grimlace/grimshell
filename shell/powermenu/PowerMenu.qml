import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// Power menu. Opened from the bar's power button it drops down from the
// button; opened from a keybind / IPC (grimshell ipc shell toggle powermenu)
// it sits in the middle of a dimmed screen.
// Keys: the action's letter runs it at once (powermenu.keys) · ↑/↓ + Enter ·
// Esc closes. Actions in powermenu.confirm need a second press.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.powermenu ?? ({})
    readonly property bool wanted: Shell.isOpen("powermenu", modelData)
    // frozen while closing so the card leaves the way it came
    property var origin: null
    readonly property bool dropdown: origin !== null
    readonly property real gap: Config.bar.margin + 8
    readonly property real barSpace: Config.bar.height + Config.bar.margin

    readonly property var known: ({
            lock: { label: "Lock", icon: "lock" },
            suspend: { label: "Suspend", icon: "bedtime" },
            hibernate: { label: "Hibernate", icon: "downloading" },
            logout: { label: "Log out", icon: "logout" },
            reboot: { label: "Restart", icon: "restart_alt" },
            poweroff: { label: "Shut down", icon: "power_settings_new" }
        })
    readonly property var actions: (cfg.actions ?? ["lock", "suspend", "logout", "reboot", "poweroff"]).filter(a => known[a] !== undefined)
    property int current: 0
    property string armed: "" // waiting for the confirming second press

    onWantedChanged: if (wanted) {
        origin = Shell.origin;
        current = dropdown ? -1 : 0;
        armed = "";
    }

    function keyOf(a: string): string {
        return (cfg.keys ?? {})[a] ?? "";
    }
    function run(a: string) {
        const confirm = Array.isArray(cfg.confirm) ? cfg.confirm : [];
        if (confirm.includes(a) && armed !== a) {
            armed = a;
            current = actions.indexOf(a);
            return;
        }
        const cmd = (cfg.commands ?? {})[a];
        Shell.close();
        if (!cmd || cmd.length === 0)
            return console.warn(`[powermenu] no command for "${a}"`);
        if (Quickshell.env("GRIMSHELL_DRYRUN"))
            return console.info(`[powermenu] dry run: ${a}: ${cmd.join(" ")}`);
        Quickshell.execDetached(cmd);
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
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "grimshell-powermenu"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // dim (centred only) + click outside closes
    Rectangle {
        anchors.fill: parent
        color: Theme.shadowColor
        opacity: win.wanted && !win.dropdown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: Shell.close()
    }

    // where the card rests
    readonly property real restX: dropdown ? Math.max(gap, Math.min(width - card.width - gap, origin.x + origin.w / 2 - card.width / 2)) : (width - card.width) / 2
    readonly property real restY: !dropdown ? (height - card.height) / 2 : origin.bottom ? height - barSpace - gap / 2 - card.height : barSpace + gap / 2

    // dropdown: revealed by sliding out from under the bar
    Item {
        id: reveal
        x: win.restX - card.shadowMargin
        y: win.dropdown && win.origin.bottom ? win.restY - card.shadowMargin : win.restY
        width: card.width + card.shadowMargin * 2
        height: card.height + card.shadowMargin
        clip: win.dropdown

        Surface {
            id: card
            width: win.cfg.width ?? 260
            height: list.implicitHeight + 12
            x: shadowMargin
            readonly property real hiddenY: win.dropdown ? (win.origin.bottom ? card.height + shadowMargin : -card.height - 4) : 0
            y: (win.dropdown && win.origin.bottom ? shadowMargin : 0) + (win.wanted ? 0 : hiddenY)
            opacity: win.wanted ? 1 : 0
            scale: win.dropdown || win.wanted ? 1 : 0.94

            Behavior on y {
                NumberAnimation {
                    duration: Theme.durSlow
                    easing.type: win.wanted ? Theme.springEasing : Theme.easing
                    easing.overshoot: Theme.springOvershoot * 0.6
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: win.dropdown ? Theme.durSlow : Theme.durNormal
                    easing.type: Theme.easing
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: Theme.durNormal
                    easing.type: Theme.springEasing
                    easing.overshoot: Theme.springOvershoot
                }
            }

            MouseArea {
                anchors.fill: parent
            }

            Item {
                anchors.fill: parent
                focus: win.wanted
                Keys.onEscapePressed: Shell.close()
                Keys.onUpPressed: win.current = (Math.max(0, win.current) - 1 + win.actions.length) % win.actions.length
                Keys.onDownPressed: win.current = (win.current + 1) % win.actions.length
                Keys.onTabPressed: win.current = (win.current + 1) % win.actions.length
                Keys.onBacktabPressed: win.current = (Math.max(0, win.current) - 1 + win.actions.length) % win.actions.length
                Keys.onReturnPressed: if (win.current >= 0)
                    win.run(win.actions[win.current])
                Keys.onEnterPressed: if (win.current >= 0)
                    win.run(win.actions[win.current])
                Keys.onPressed: e => {
                    const t = e.text.toLowerCase();
                    if (!t || e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                        return;
                    const a = win.actions.find(x => win.keyOf(x).toLowerCase() === t);
                    if (a) {
                        e.accepted = true;
                        win.run(a);
                    }
                }

                ColumnLayout {
                    id: list
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    spacing: 2

                    Repeater {
                        model: win.actions
                        delegate: Item {
                            id: row
                            required property string modelData
                            required property int index
                            readonly property var info: win.known[modelData]
                            readonly property bool danger: modelData === "poweroff" || modelData === "reboot"
                            readonly property bool isArmed: win.armed === modelData
                            readonly property bool lit: win.current === index
                            Layout.fillWidth: true
                            implicitHeight: 40

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusSm + 2
                                color: row.isArmed ? Qt.alpha(Theme.error, 0.16) : mouse.pressed ? Theme.pressed : row.lit ? Theme.hover : "transparent"
                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durFast
                                    }
                                }
                            }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 10
                                spacing: 12
                                MaterialIcon {
                                    icon: row.info.icon
                                    size: 19
                                    color: row.isArmed || (row.danger && row.lit) ? Theme.error : row.lit ? Theme.text : Theme.ink
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: row.isArmed ? `Press again to ${row.info.label.toLowerCase()}` : row.info.label
                                    elide: Text.ElideRight
                                    color: row.isArmed ? Theme.error : Theme.text
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontSize
                                }
                                // key hint
                                Rectangle {
                                    visible: win.keyOf(row.modelData) !== ""
                                    implicitWidth: Math.max(22, hint.implicitWidth + 10)
                                    implicitHeight: 22
                                    radius: 6
                                    color: "transparent"
                                    border.width: 1
                                    border.color: row.lit ? Theme.outline : Theme.line
                                    Text {
                                        id: hint
                                        anchors.centerIn: parent
                                        text: win.keyOf(row.modelData).toUpperCase()
                                        color: row.lit ? Theme.textDim : Theme.textFaint
                                        font.family: Theme.fontMono
                                        font.pixelSize: Theme.fontSizeTiny + 1
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                            MouseArea {
                                id: mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.run(row.modelData)
                                onContainsMouseChanged: if (containsMouse)
                                    win.current = row.index
                            }
                        }
                    }
                }
            }
        }
    }
}
