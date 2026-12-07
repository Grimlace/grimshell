import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.services
import qs.theme
import qs.components

// Polkit agent: the password prompt when an app asks for admin rights
// (mounting a disk, changing system settings, `pkexec` …), on a dimmed screen.
// Enter: authenticate · Esc: cancel. Only one agent can run per session:
// with another one (polkit-gnome, DMS …) still running this one stays idle.
// Lua: polkit = { enabled = true }
Scope {
    id: root

    // Loaded by shell.qml only when polkit.enabled, and never in test runs: the
    // agent registers with the real system polkit. GRIMSHELL_POLKIT_PREVIEW=1
    // (dev/headless) shows the dialog with a made-up request and no agent.
    readonly property bool preview: (Quickshell.env("GRIMSHELL_POLKIT_PREVIEW") ?? "") !== ""

    LazyLoader {
        id: agentLoader
        active: !root.preview
        PolkitAgent {}
    }
    QtObject {
        id: fake
        property string message: "Authentication is needed to mount Backup (sdb1)"
        property string actionId: "org.freedesktop.udisks2.filesystem-mount-system"
        property var selectedIdentity: ({ displayName: "grim" })
        property bool isResponseRequired: true
        property bool responseVisible: false
        property string inputPrompt: "Password: "
        property string supplementaryMessage: ""
        property bool supplementaryIsError: false
        property bool isCompleted: false
        signal authenticationFailed
        function submit(v) {
            authenticationFailed();
        }
        function cancelAuthenticationRequest() {
            isCompleted = true;
        }
    }
    readonly property var agent: agentLoader.item
    readonly property var flow: preview ? fake : (agent?.flow ?? null)
    readonly property bool wanted: flow !== null && !flow.isCompleted && (preview || (agent?.isActive ?? false))

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Niri.focusedWorkspace?.output) ?? Quickshell.screens[0] ?? null
        visible: root.wanted || card.opacity > 0.01
        color: "transparent"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "grimshell-polkit"
        WlrLayershell.keyboardFocus: root.wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        property string error: ""
        function submit() {
            if (root.flow?.isResponseRequired) {
                error = "";
                root.flow.submit(input.text);
                input.text = "";
            }
        }
        function cancel() {
            root.flow?.cancelAuthenticationRequest();
        }

        Connections {
            target: root.flow
            function onAuthenticationFailed() {
                win.error = root.flow?.supplementaryMessage || "Wrong password";
                shake.restart();
            }
        }
        function reset() {
            error = "";
            input.text = "";
            input.forceActiveFocus();
        }
        Component.onCompleted: if (root.wanted)
            Qt.callLater(reset)
        Connections {
            target: root
            function onWantedChanged() {
                if (root.wanted)
                    win.reset();
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.scrim
            opacity: root.wanted ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durNormal
                }
            }
        }
        MouseArea {
            anchors.fill: parent
        }

        Surface {
            id: card
            width: 400
            height: body.implicitHeight + 40
            anchors.centerIn: parent
            opacity: root.wanted ? 1 : 0
            scale: root.wanted ? 1 : 0.95
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durNormal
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
            transform: Translate {
                id: shakeT
            }
            SequentialAnimation {
                id: shake
                loops: 2
                NumberAnimation {
                    target: shakeT
                    property: "x"
                    to: -9
                    duration: 45
                }
                NumberAnimation {
                    target: shakeT
                    property: "x"
                    to: 9
                    duration: 90
                }
                NumberAnimation {
                    target: shakeT
                    property: "x"
                    to: 0
                    duration: 45
                }
            }

            ColumnLayout {
                id: body
                x: 22
                y: 20
                width: parent.width - 44
                spacing: 10

                RowLayout {
                    spacing: 12
                    Rectangle {
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: 20
                        color: Theme.accentSoft
                        MaterialIcon {
                            anchors.centerIn: parent
                            icon: "admin_panel_settings"
                            size: 22
                            color: Theme.primary
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: "Authentication required"
                            color: Theme.text
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontSize + 2
                            font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: root.flow?.selectedIdentity ? `as ${root.flow.selectedIdentity.displayName ?? root.flow.selectedIdentity.name ?? ""}` : ""
                            elide: Text.ElideRight
                            color: Theme.textMuted
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    text: root.flow?.message ?? ""
                    wrapMode: Text.Wrap
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize - 0.5
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.flow?.actionId ?? ""
                    elide: Text.ElideMiddle
                    color: Theme.textFaint
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny + 1
                }

                // password
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    implicitHeight: 38
                    radius: Theme.radiusSm + 2
                    color: Theme.surface
                    border.width: 1
                    border.color: win.error ? Theme.error : input.activeFocus ? Theme.accentLine : Theme.frame
                    TextInput {
                        id: input
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        enabled: root.flow?.isResponseRequired ?? false
                        echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                        passwordCharacter: "•"
                        color: Theme.text
                        selectionColor: Theme.accentSoft
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSize
                        clip: true
                        Keys.onReturnPressed: win.submit()
                        Keys.onEnterPressed: win.submit()
                        Keys.onEscapePressed: win.cancel()
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: input.text === ""
                            text: root.flow?.isResponseRequired ? (root.flow.inputPrompt || "Password").replace(/:\s*$/, "") : "Checking…"
                            color: Theme.textFaint
                            font: input.font
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: win.error || (root.flow?.supplementaryIsError ? "" : root.flow?.supplementaryMessage ?? "")
                    wrapMode: Text.Wrap
                    color: win.error ? Theme.error : Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    spacing: 8
                    Item {
                        Layout.fillWidth: true
                    }
                    QuickTile {
                        implicitWidth: 96
                        implicitHeight: 34
                        icon: "close"
                        label: "Cancel"
                        onClicked: win.cancel()
                    }
                    QuickTile {
                        implicitWidth: 140
                        implicitHeight: 34
                        icon: "lock_open"
                        label: "Authenticate"
                        on: true
                        enabled: root.flow?.isResponseRequired ?? false
                        onClicked: win.submit()
                    }
                }
            }
        }
    }
}
