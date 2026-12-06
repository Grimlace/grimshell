import QtQuick
import qs.services
import qs.theme
import qs.components

// Grouped system status: network · bluetooth · audio · battery.
// Click opens the control center; scroll changes volume; middle click mutes.
// Options: parts = { "network", "bluetooth", "audio", "battery" } (any subset/order),
// battery_text = true. The single items "audio", "network", … use this with one part.
BarButton {
    id: root

    required property var item
    required property var bar
    property var parts: item.parts ?? ["network", "bluetooth", "audio", "battery"]

    padX: 8
    tooltip: parts.map(p => ({
                network: Network.summary,
                bluetooth: `Bluetooth: ${BluetoothState.summary}`,
                audio: Audio.muted ? "Muted" : `Volume ${Math.round(Audio.volume * 100)}%`,
                battery: Battery.summary
            })[p] ?? "").filter(s => s).join("\n")

    onClicked: button => {
        if (button === "middle")
            Audio.toggleMute();
        else
            Shell.toggle("controlcenter", root.bar?.screen);
    }
    scrollable: true
    onScrolled: dir => Audio.changeVolume(dir)

    Row {
        spacing: 8

        Repeater {
            model: root.parts

            delegate: Item {
                id: part
                required property string modelData
                readonly property bool isBattery: modelData === "battery"
                readonly property color fg: isBattery && Battery.low ? Theme.error : root.hovered ? Theme.text : Theme.ink

                visible: !isBattery || Battery.present
                width: isBattery ? batteryRow.implicitWidth : Theme.barIconSize
                height: Theme.barIconSize

                MaterialIcon {
                    visible: !part.isBattery
                    size: Theme.barIconSize
                    anchors.centerIn: parent
                    icon: ({
                            network: Network.icon,
                            bluetooth: BluetoothState.icon,
                            audio: Audio.icon
                        })[part.modelData] ?? "help"
                    color: part.fg
                }

                Row {
                    id: batteryRow
                    visible: part.isBattery
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    BatteryIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        level: Battery.percent / 100
                        color: part.fg
                    }
                    Text {
                        visible: root.item.battery_text !== false
                        anchors.verticalCenter: parent.verticalCenter
                        text: `${Math.round(Battery.percent)}%`
                        color: part.fg
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.barFontSize - 2.5
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                    }
                    MaterialIcon {
                        visible: Battery.charging
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "bolt"
                        size: 12
                        filled: true
                        color: part.fg
                    }
                }
            }
        }
    }
}
