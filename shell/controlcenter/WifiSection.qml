import QtQuick
import QtQuick.Controls.Basic as QQC
import QtQuick.Layouts
import qs.services
import qs.theme
import qs.components

// Wi-Fi: on/off in the header, networks below. Click: connect (asks for a
// password inline when needed) / disconnect; right click: forget.
Section {
    id: root

    property string askingFor: "" // network name waiting for a password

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
        icon: "lan"
        selected: true
        title: Network.wiredDevice?.name ?? "Wired"
        subtitle: "Connected · Ethernet"
        interactive: false
    }

    Text {
        visible: Network.wifiAvailable && !Network.wifiEnabled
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
            spacing: 2

            ListRow {
                icon: Network.signalIcon(net.strength)
                selected: net.modelData.connected
                title: net.modelData.name
                subtitle: net.modelData.connected ? "Connected" : net.modelData.stateChanging ? "Connecting…" : net.modelData.known ? "Saved" : ""
                meta: `${Math.round(net.strength * 100)}%`
                onClicked: b => {
                    if (b === "right" && net.modelData.known)
                        net.modelData.forget();
                    else if (net.modelData.connected)
                        net.modelData.disconnect();
                    else if (Network.needsPassword(net.modelData))
                        root.askingFor = root.askingFor === net.modelData.name ? "" : net.modelData.name;
                    else
                        Network.connect(net.modelData);
                }
                MaterialIcon {
                    visible: Network.secured(net.modelData)
                    icon: "lock"
                    size: 13
                    color: Theme.textFaint
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // inline password prompt
            RowLayout {
                visible: root.askingFor === net.modelData.name
                Layout.fillWidth: true
                Layout.leftMargin: 36
                Layout.rightMargin: 8
                Layout.bottomMargin: 6
                spacing: 6

                QQC.TextField {
                    id: pw
                    Layout.fillWidth: true
                    echoMode: TextInput.Password
                    placeholderText: "Password"
                    placeholderTextColor: Theme.textFaint
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                    selectionColor: Theme.accentSoft
                    leftPadding: 10
                    background: Rectangle {
                        implicitHeight: 30
                        radius: Theme.radiusSm
                        color: Theme.surface
                        border.width: 1
                        border.color: pw.activeFocus ? Theme.accentLine : Theme.frameStrong
                    }
                    onVisibleChanged: if (visible)
                        forceActiveFocus()
                    onAccepted: {
                        Network.connect(net.modelData, text);
                        text = "";
                        root.askingFor = "";
                    }
                    Keys.onEscapePressed: root.askingFor = ""
                }
                IconButton {
                    size: 30
                    icon: "arrow_forward"
                    onClicked: pw.accepted()
                }
            }
        }
    }
}
