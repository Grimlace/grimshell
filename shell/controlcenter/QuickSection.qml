import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.theme
import qs.components

// Power profile + toggles. Tiles (control_center.quick, any order/subset):
//   dnd · awake (pauses idle: lock / screen off / suspend) · airplane · mic · dark ·
//   profile (cycles the power profile)
// control_center.power_profile = false hides the profile switch above them.
Section {
    id: root

    readonly property var tiles: Config.data.control_center?.quick ?? ["dnd", "awake", "airplane", "mic", "dark", "profile"]
    readonly property string profile: ({
            [PowerProfile.PowerSaver]: "saver",
            [PowerProfile.Balanced]: "balanced",
            [PowerProfile.Performance]: "performance"
        })[PowerProfiles.profile] ?? ""
    readonly property bool showSwitch: Config.data.control_center?.power_profile !== false
    readonly property var profiles: ["saver", "balanced"].concat(PowerProfiles.hasPerformanceProfile ? ["performance"] : [])
    function setProfile(key: string) {
        PowerProfiles.profile = ({
                saver: PowerProfile.PowerSaver,
                balanced: PowerProfile.Balanced,
                performance: PowerProfile.Performance
            })[key];
    }
    readonly property bool airplane: !Network.wifiEnabled && !BluetoothState.enabled

    title: "Quick settings"
    summary: [profile ? profile[0].toUpperCase() + profile.slice(1) : "", Shell.flag("awake") ? "Awake" : "", Shell.flag("dnd") ? "DND" : ""].filter(s => s).join(" · ")
    collapsed: Shell.isCollapsed("quick")
    onToggleRequested: Shell.toggleCollapsed("quick")

    Text {
        visible: root.profile !== "" && root.showSwitch
        Layout.leftMargin: 8
        Layout.topMargin: 2
        Layout.bottomMargin: 4
        text: "POWER PROFILE"
        color: Theme.textFaint
        font.family: Theme.fontMono
        font.pixelSize: 10
        font.weight: Font.Bold
        font.letterSpacing: 0.8
    }
    Segmented {
        visible: root.profile !== "" && root.showSwitch
        Layout.fillWidth: true
        Layout.bottomMargin: 8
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
        current: root.profile
        onPicked: key => PowerProfiles.profile = ({
                saver: PowerProfile.PowerSaver,
                balanced: PowerProfile.Balanced,
                performance: PowerProfile.Performance
            })[key]
    }

    GridLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 4
        columns: 3
        columnSpacing: 6
        rowSpacing: 6

        Repeater {
            model: root.tiles
            delegate: QuickTile {
                id: tile
                required property string modelData
                readonly property var spec: ({
                        dnd: {
                            icon: "do_not_disturb_on",
                            label: "DND",
                            on: Shell.flag("dnd"),
                            tip: "Do not disturb"
                        },
                        awake: {
                            icon: "coffee",
                            label: "Awake",
                            on: Shell.flag("awake"),
                            tip: "Keep the screen on: no auto-lock, screen off or suspend"
                        },
                        profile: root.profile === "" ? null : {
                            icon: ({ saver: "energy_savings_leaf", balanced: "balance", performance: "speed" })[root.profile],
                            label: root.profile[0].toUpperCase() + root.profile.slice(1),
                            on: root.profile !== "balanced",
                            tip: "Power profile (click: next)"
                        },
                        airplane: {
                            icon: "flight",
                            label: "Airplane",
                            on: root.airplane,
                            tip: "Wi-Fi and Bluetooth off"
                        },
                        mic: {
                            icon: Audio.micMuted ? "mic_off" : "mic",
                            label: "Mic mute",
                            on: Audio.micMuted,
                            tip: "Mute the microphone"
                        },
                        dark: {
                            icon: "dark_mode",
                            label: "Dark",
                            on: Theme.dark,
                            tip: "Dark theme (also sets the system scheme)"
                        }
                    })[modelData] ?? null

                visible: spec !== null
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: spec?.icon ?? ""
                label: spec?.label ?? modelData
                on: spec?.on ?? false
                tooltip: spec?.tip ?? ""
                onClicked: {
                    switch (modelData) {
                    case "dnd":
                    case "awake":
                        Shell.setFlag(modelData, !on);
                        break;
                    case "airplane":
                        Network.setWifiEnabled(root.airplane);
                        BluetoothState.setEnabled(root.airplane);
                        break;
                    case "mic":
                        Audio.toggleMicMute();
                        break;
                    case "dark":
                        Theme.toggleMode();
                        break;
                    case "profile":
                        root.setProfile(root.profiles[(root.profiles.indexOf(root.profile) + 1) % root.profiles.length]);
                        break;
                    }
                }
            }
        }
    }
}
