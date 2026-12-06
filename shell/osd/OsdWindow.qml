import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// The volume / brightness / mic indicator. Shown on the focused output,
// never takes input.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.osd ?? ({})
    readonly property bool top: (cfg.position ?? "bottom") === "top"
    readonly property bool onThisScreen: (Niri.focusedWorkspace?.output ?? Quickshell.screens[0]?.name) === modelData.name
    readonly property bool wanted: Osd.showing && onThisScreen

    readonly property var info: ({
            volume: {
                icon: Audio.icon,
                value: Audio.volume / Math.max(1, Audio.maxVolume),
                text: Audio.muted ? "muted" : `${Math.round(Audio.volume * 100)}`,
                off: Audio.muted
            },
            mic: {
                icon: Audio.micMuted ? "mic_off" : "mic",
                value: Audio.micVolume,
                text: Audio.micMuted ? "muted" : `${Math.round(Audio.micVolume * 100)}`,
                off: Audio.micMuted
            },
            brightness: {
                icon: Brightness.icon,
                value: Brightness.value,
                text: `${Math.round(Brightness.value * 100)}`,
                off: false
            }
        })[Osd.kind] ?? ({})

    visible: wanted || card.opacity > 0.01
    color: "transparent"
    anchors.top: top
    anchors.bottom: !top
    implicitWidth: card.width + 48
    implicitHeight: card.height + 48 + (cfg.margin ?? 48)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-desktop-osd"
    mask: Region {}

    Surface {
        id: card
        width: 280
        height: 48
        radius: height / 2
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.top ? (win.cfg.margin ?? 48) + (win.wanted ? 0 : -12) : win.height - height - (win.cfg.margin ?? 48) + (win.wanted ? 0 : 12)
        opacity: win.wanted ? 1 : 0
        Behavior on y {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.springEasing
                easing.overshoot: Theme.springOvershoot
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: 16
            spacing: 12

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                icon: win.info.icon ?? ""
                size: 20
                color: win.info.off ? Theme.textMuted : Theme.text
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: card.width - 16 * 2 - 20 - 36 - 12 * 2
                height: 6
                radius: 3
                color: Theme.track
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, win.info.value ?? 0))
                    height: parent.height
                    radius: 3
                    color: win.info.off ? Theme.textFaint : Theme.primary
                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durFast
                            easing.type: Theme.easing
                        }
                    }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                horizontalAlignment: Text.AlignRight
                text: win.info.text ?? ""
                color: Theme.textDim
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
}
