import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import qs.services
import qs.theme
import qs.components

// One control center section on its own, dropped down from its bar icon
// (status mode = "split"): "quick:network" → Wi-Fi, "quick:bluetooth",
// "quick:audio" → sound, "quick:battery" → battery + power profile.
// Same sizes as the control center (control_center.scale); width:
// control_center.panel_width.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.control_center ?? ({})
    readonly property real zoom: Math.max(0.7, Math.min(1.6, cfg.scale ?? 1.12))
    readonly property bool wanted: Shell.open.startsWith("quick:") && Shell.isOpen(Shell.open, modelData)
    // frozen while closing so the card leaves the way it came
    property string part: ""
    property var origin: null
    readonly property real gap: Config.bar.margin + 8
    readonly property real barSpace: Config.bar.height + Config.bar.margin
    readonly property bool fromBottom: origin?.bottom ?? false

    onWantedChanged: {
        if (wanted) {
            part = Shell.open.slice(6);
            origin = Shell.origin;
        }
        scanFor(wanted ? part : "");
    }
    Connections {
        target: Shell
        // another icon clicked while one panel is open
        function onOpenChanged() {
            if (win.wanted && Shell.open.slice(6) !== win.part) {
                win.part = Shell.open.slice(6);
                win.origin = Shell.origin;
                win.scanFor(win.part);
            }
        }
    }
    property string scanning: ""
    function scanFor(p: string) {
        if (scanning === "network")
            Network.scanRequests -= 1;
        if (scanning === "bluetooth")
            BluetoothState.setDiscovering(false);
        scanning = p;
        if (p === "network")
            Network.scanRequests += 1;
        if (p === "bluetooth")
            BluetoothState.setDiscovering(true);
    }

    visible: wanted || card.opacity > 0.01
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // below the bar (its exclusive zone), so clicking another bar icon
    // reaches the bar and switches panels
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "grimshell-quickpanel"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.close()
    }

    readonly property real cardW: Math.min((cfg.panel_width ?? 380) * zoom, width - gap * 2)
    readonly property real maxH: height - gap * 1.5
    readonly property real restX: origin ? Math.max(gap, Math.min(width - cardW - gap, origin.x + origin.w / 2 - cardW / 2)) : width - cardW - gap
    readonly property real restY: fromBottom ? height - gap / 2 - card.height : gap / 2

    // revealed by sliding out from under the bar
    Item {
        x: win.restX - card.shadowMargin
        y: win.fromBottom ? win.restY - card.shadowMargin : win.restY
        width: card.width + card.shadowMargin * 2
        height: card.height + card.shadowMargin
        clip: true

        Surface {
            id: card
            width: win.cardW
            height: Math.min((body.implicitHeight + 16) * win.zoom, win.maxH)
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
                    duration: Theme.durNormal
                    easing.type: Theme.easing
                }
            }

            MouseArea {
                anchors.fill: parent
            }

            Item {
                width: parent.width / win.zoom
                height: parent.height / win.zoom
                scale: win.zoom
                transformOrigin: Item.TopLeft
                focus: win.wanted
                Keys.onEscapePressed: Shell.close()

                Flickable {
                    id: flick
                    anchors.fill: parent
                    anchors.margins: 8
                    contentHeight: body.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: body
                        width: flick.width
                        spacing: 8

                        Loader {
                            Layout.fillWidth: true
                            sourceComponent: ({
                                    network: wifiC,
                                    bluetooth: btC,
                                    audio: soundC,
                                    battery: batteryC
                                })[win.part] ?? null
                        }
                    }
                }
            }
        }
    }

    // the sections open, whatever their collapsed state in the control center
    Component {
        id: wifiC
        WifiSection {
            collapsed: false
        }
    }
    Component {
        id: btC
        BluetoothSection {
            collapsed: false
        }
    }
    Component {
        id: soundC
        ColumnLayout {
            spacing: 8
            HeroSlider {
                Layout.fillWidth: true
                implicitHeight: win.cfg.slider_height ?? 40
                icon: Audio.icon
                label: "Volume"
                value: Audio.volume / Math.max(1, Audio.maxVolume)
                muted: Audio.muted
                valueText: Audio.muted ? "muted" : `${Math.round(Audio.volume * 100)}%`
                onMoved: v => Audio.setVolume(v * Math.max(1, Audio.maxVolume))
                onScrolled: d => Audio.changeVolume(d)
                onMiddleClicked: Audio.toggleMute()
                onIconClicked: Audio.toggleMute()
            }
            SoundSection {
                collapsed: false
            }
        }
    }
    Component {
        id: batteryC
        BatteryBox {}
    }

    // battery: level, time left, power profile
    component BatteryBox: Section {
        readonly property var dev: UPower.displayDevice
        function span(sec: real): string {
            if (!sec || sec <= 0)
                return "";
            const h = Math.floor(sec / 3600), m = Math.round((sec % 3600) / 60);
            return h > 0 ? `${h} h ${m} min` : `${m} min`;
        }
        readonly property string timeText: Battery.charging ? (span(dev?.timeToFull) ? span(dev?.timeToFull) + " until full" : "Charging") : (span(dev?.timeToEmpty) ? span(dev?.timeToEmpty) + " left" : "On battery")
        readonly property string profile: ({
                [PowerProfile.PowerSaver]: "saver",
                [PowerProfile.Balanced]: "balanced",
                [PowerProfile.Performance]: "performance"
            })[PowerProfiles.profile] ?? ""

        title: "Battery"
        summary: Battery.summary
        collapsed: false

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 8
            spacing: 14
            BatteryIcon {
                level: Battery.percent / 100
                color: Battery.low ? Theme.error : Theme.primary
                scale: 1.8
                Layout.leftMargin: 8
                Layout.rightMargin: 8
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    text: `${Math.round(Battery.percent)}%`
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize + 8
                    font.weight: Font.DemiBold
                }
                Text {
                    text: timeText
                    color: Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                }
            }
        }
        Segmented {
            visible: profile !== ""
            Layout.fillWidth: true
            Layout.margins: 4
            options: [
                {
                    key: "saver",
                    label: "Saver"
                },
                {
                    key: "balanced",
                    label: "Balanced"
                }
            ].concat(PowerProfiles.hasPerformanceProfile ? [
                    {
                        key: "performance",
                        label: "Performance"
                    }
                ] : [])
            current: profile
            onPicked: key => PowerProfiles.profile = ({
                    saver: PowerProfile.PowerSaver,
                    balanced: PowerProfile.Balanced,
                    performance: PowerProfile.Performance
                })[key]
        }
    }
}
