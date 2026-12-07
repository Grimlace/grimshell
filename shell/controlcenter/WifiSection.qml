import QtQuick
import QtQuick.Controls.Basic as QQC
import QtQuick.Layouts
import qs.services
import qs.theme
import qs.components

// Wi-Fi: on/off in the header, networks below. Click: connect (asks for a
// password inline when needed) / disconnect (asks first); right click: forget.
// The QR button on a saved network shows a code to join it from a phone.
Section {
    id: root

    property string askingFor: "" // network name waiting for a password
    property string confirmFor: "" // connected network waiting for "disconnect?"
    property string sharing: "" // network whose QR code shows

    title: "Wi-Fi"
    summary: Network.summary
    collapsed: Shell.isCollapsed("wifi")
    onToggleRequested: Shell.toggleCollapsed("wifi")
    shown: Network.wifiAvailable || Network.wired

    headerExtra: Toggle {
        visible: Network.wifiAvailable
        checked: Network.wifiEnabled
        anchors.verticalCenter: parent.verticalCenter
        onToggled: v => Network.setWifiEnabled(v)
    }

    ListRow {
        visible: Network.wired
        Layout.columnSpan: root.columns
        icon: "lan"
        selected: true
        title: Network.wiredDevice?.name ?? "Wired"
        subtitle: "Connected · Ethernet"
        interactive: false
    }

    Text {
        visible: Network.wifiAvailable && !Network.wifiEnabled
        Layout.columnSpan: root.columns
        Layout.margins: 8
        text: "Wi-Fi is off"
        color: Theme.textFaint
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontSizeSmall
    }

    Repeater {
        model: Network.wifiEnabled ? Network.networks.slice(0, Config.data.control_center?.max_networks ?? 6) : []
        delegate: ColumnLayout {
            id: net
            required property var modelData
            readonly property real strength: Network.strength(modelData)
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 2

            ListRow {
                id: netRow
                icon: Network.signalIcon(net.strength)
                selected: net.modelData.connected
                title: net.modelData.name
                subtitle: net.modelData.connected ? "Connected" : net.modelData.stateChanging ? "Connecting…" : net.modelData.known ? "Saved" : ""
                meta: `${Math.round(net.strength * 100)}%`
                onClicked: b => {
                    if (b === "right" && net.modelData.known)
                        net.modelData.forget();
                    else if (net.modelData.connected) {
                        root.askingFor = "";
                        root.confirmFor = root.confirmFor === net.modelData.name ? "" : net.modelData.name;
                    } else if (Network.needsPassword(net.modelData)) {
                        root.confirmFor = "";
                        root.askingFor = root.askingFor === net.modelData.name ? "" : net.modelData.name;
                    }
                    else
                        Network.connect(net.modelData);
                }
                IconButton {
                    visible: net.modelData.known
                    framed: false
                    size: 22
                    iconSize: 15
                    icon: "qr_code_2"
                    tooltip: "Share with a QR code"
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.sharing = root.sharing === net.modelData.name ? "" : net.modelData.name
                }
                MaterialIcon {
                    visible: Network.secured(net.modelData)
                    icon: "lock"
                    size: 13
                    color: Theme.textFaint
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // inline password prompt, lined up with the network name (row
            // padding 8 + icon 18 + gap 10) and the row's right edge
            Item {
                // grows / fades in and out, so moving from one network's
                // prompt to another's slides instead of jumping
                readonly property bool open: root.askingFor === net.modelData.name
                visible: implicitHeight > 0.5
                Layout.fillWidth: true
                implicitHeight: open ? 40 : 0
                opacity: open ? 1 : 0
                clip: true
                Behavior on implicitHeight {
                    NumberAnimation {
                        duration: Theme.durNormal
                        easing.type: Theme.easing
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durNormal
                    }
                }

                QQC.TextField {
                    id: pw
                    x: 36
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - go.width - 8 - 6
                    height: 32
                    echoMode: TextInput.Password
                    placeholderText: "Password"
                    placeholderTextColor: Theme.textFaint
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                    selectionColor: Theme.accentSoft
                    leftPadding: 10
                    rightPadding: 10
                    verticalAlignment: TextInput.AlignVCenter
                    background: Rectangle {
                        radius: Theme.radiusSm
                        color: Theme.surface
                        border.width: 1
                        border.color: pw.activeFocus ? Theme.accentLine : Theme.frameStrong
                    }
                    // focus when its row opens (also if it reopens mid-animation)
                    readonly property bool want: parent.open
                    onWantChanged: if (want)
                        forceActiveFocus()
                    onAccepted: {
                        Network.connect(net.modelData, text);
                        text = "";
                        root.askingFor = "";
                    }
                    Keys.onEscapePressed: root.askingFor = ""
                }
                IconButton {
                    id: go
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    size: 32
                    icon: "arrow_forward"
                    onClicked: pw.accepted()
                }
            }

            // "disconnect?" — clicking the connected network asks first
            Item {
                // grows / fades in and out, so moving from one network's
                // prompt to another's slides instead of jumping
                readonly property bool open: root.confirmFor === net.modelData.name
                visible: implicitHeight > 0.5
                Layout.fillWidth: true
                implicitHeight: open ? 40 : 0
                opacity: open ? 1 : 0
                clip: true
                Behavior on implicitHeight {
                    NumberAnimation {
                        duration: Theme.durNormal
                        easing.type: Theme.easing
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durNormal
                    }
                }

                Text {
                    x: 36
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - buttons.width - 16
                    text: "Disconnect from this network?"
                    elide: Text.ElideRight
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                }
                Row {
                    id: buttons
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    ChoiceButton {
                        label: "No"
                        onClicked: root.confirmFor = ""
                    }
                    ChoiceButton {
                        label: "Disconnect"
                        danger: true
                        onClicked: {
                            root.confirmFor = "";
                            net.modelData.disconnect();
                        }
                    }
                }
            }

            // QR code to share it (a Loader, so hiding it deletes the image)
            Loader {
                active: root.sharing === net.modelData.name
                visible: active
                Layout.fillWidth: true
                Layout.leftMargin: 36
                Layout.rightMargin: 8
                Layout.bottomMargin: 8
                sourceComponent: WifiShare {
                    ssid: net.modelData.name
                    secured: Network.secured(net.modelData)
                    onCloseRequested: root.sharing = ""
                }
            }
        }
    }

    component ChoiceButton: Rectangle {
        id: cb
        property string label
        property bool danger: false
        signal clicked
        implicitWidth: cbText.implicitWidth + 22
        implicitHeight: 28
        radius: Theme.radiusSm
        color: cbMouse.pressed ? Theme.pressed : cbMouse.containsMouse ? (danger ? Qt.alpha(Theme.error, 0.22) : Theme.hover) : (danger ? Qt.alpha(Theme.error, 0.14) : "transparent")
        border.width: 1
        border.color: danger ? Qt.alpha(Theme.error, 0.5) : Theme.frameStrong
        Text {
            id: cbText
            anchors.centerIn: parent
            text: cb.label
            color: cb.danger ? Theme.error : Theme.text
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSizeSmall
        }
        MouseArea {
            id: cbMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: cb.clicked()
        }
    }
}
