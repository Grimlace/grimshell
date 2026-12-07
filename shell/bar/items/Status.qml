import QtQuick
import qs.services
import qs.theme
import qs.components

// System status: network · bluetooth · audio · battery.
//   mode = "mesh" (default): one button; click opens the control center.
//   mode = "split": one button per indicator; each opens just its own panel
//     (Wi-Fi networks, Bluetooth devices, sound, battery).
// Scroll changes volume; middle click mutes. Options: parts = { "network",
// "bluetooth", "audio", "battery" } (any subset/order), battery_text = true,
// mode (also status.mode for every status item). The single items "audio",
// "network" … use this with one part.
BarButton {
    id: root

    required property var item
    required property var bar
    property var parts: item.parts ?? ["network", "bluetooth", "audio", "battery"]
    // a single item ("network", "audio" …) is always its own button + panel
    readonly property bool split: item.id !== "status" || (item.mode ?? Config.data.status?.mode ?? "mesh") === "split"

    function tip(p: string): string {
        return ({
                network: Network.summary,
                bluetooth: `Bluetooth: ${BluetoothState.summary}`,
                audio: Audio.muted ? "Muted" : `Volume ${Math.round(Audio.volume * 100)}%`,
                battery: Battery.summary
            })[p] ?? "";
    }

    padX: split ? 0 : 8
    bare: split
    clickable: !split
    hoverEnabled: !split
    active: !split && Shell.isOpen("controlcenter", root.bar?.screen)
    tooltip: split ? "" : parts.map(p => tip(p)).filter(s => s).join("\n")

    onClicked: button => {
        if (button === "middle")
            Audio.toggleMute();
        else
            Shell.toggle("controlcenter", root.bar?.screen);
    }
    scrollable: !split
    onScrolled: dir => Audio.changeVolume(dir)

    // mesh: icons side by side in one button
    Row {
        visible: !root.split
        spacing: 8
        Repeater {
            model: root.split ? [] : root.parts
            delegate: Indicator {
                required property string modelData
                part: modelData
                lit: root.hovered
            }
        }
    }

    // split: a button each
    Row {
        visible: root.split
        spacing: Config.bar.spacing ?? 4
        Repeater {
            model: root.split ? root.parts : []
            delegate: BarButton {
                id: single
                required property string modelData
                readonly property string panel: "quick:" + modelData
                visible: modelData !== "battery" || Battery.present
                padX: 7
                tooltip: root.tip(modelData)
                active: Shell.isOpen(panel, root.bar?.screen)
                onClicked: button => {
                    if (button === "middle" && modelData === "audio")
                        return Audio.toggleMute();
                    if (button === "right")
                        return Shell.toggle("controlcenter", root.bar?.screen);
                    const p = single.mapToItem(null, 0, 0);
                    Shell.toggle(panel, root.bar?.screen, { x: p.x, w: single.width, bottom: Config.bar.position === "bottom" });
                }
                scrollable: modelData === "audio"
                onScrolled: dir => Audio.changeVolume(dir)
                Indicator {
                    part: single.modelData
                    lit: single.hovered || single.active
                }
            }
        }
    }

    component Indicator: Item {
        id: ind
        property string part
        property bool lit: false
        readonly property bool isBattery: part === "battery"
        readonly property color fg: isBattery && Battery.low ? Theme.error : lit ? Theme.barText : Theme.barInk

        visible: !isBattery || Battery.present
        width: isBattery ? batteryRow.implicitWidth : Theme.barIconSize
        height: Theme.barIconSize

        MaterialIcon {
            visible: !ind.isBattery
            size: Theme.barIconSize
            anchors.centerIn: parent
            icon: ({
                    network: Network.icon,
                    bluetooth: BluetoothState.icon,
                    audio: Audio.icon
                })[ind.part] ?? "help"
            color: ind.fg
        }

        Row {
            id: batteryRow
            visible: ind.isBattery
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            BatteryIcon {
                anchors.verticalCenter: parent.verticalCenter
                level: Battery.percent / 100
                color: ind.fg
            }
            Text {
                visible: root.item.battery_text !== false
                anchors.verticalCenter: parent.verticalCenter
                text: `${Math.round(Battery.percent)}%`
                color: ind.fg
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
                color: ind.fg
            }
        }
    }
}
