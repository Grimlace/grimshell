import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// Control center: a wide panel that slides in from the right under the bar.
// Header (who/uptime/actions) · two hero sliders · two scrolling columns of
// collapsible sections. Lua:
//   control_center = { width = 820, height = 640,
//     left = { "sound" }, right = { "wifi", "bluetooth", "displays", "quick" },
//     sound = { "now_playing", "apps", "output", "input" },
//     quick = { "dnd", "awake", "airplane", "mic", "dark" },
//     collapsed = { "displays", "sound.output", "sound.input" } }
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.control_center ?? ({})
    // the left column's share of the width (control_center.split)
    readonly property real split: Math.max(0.2, Math.min(0.8, cfg.split ?? 0.5))
    // everything inside drawn larger or smaller (text, rows, boxes): control_center.scale
    readonly property real zoom: Math.max(0.7, Math.min(1.6, cfg.scale ?? 1.12))
    readonly property bool wanted: Shell.isOpen("controlcenter", modelData)
    readonly property real gap: Config.bar.margin + 8

    // stays mapped while the close animation runs
    visible: wanted || card.opacity > 0.01
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // sit below the bar (respect its exclusive zone), above windows
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "grimshell-controlcenter"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    onWantedChanged: if (wanted) {
        Brightness.refresh();
        SystemInfo.refresh();
        Displays.refresh();
    }

    // scan Wi-Fi / Bluetooth only while open
    Connections {
        target: win
        function onWantedChanged() {
            Network.scanRequests += win.wanted ? 1 : -1;
            BluetoothState.setDiscovering(win.wanted && !Shell.isCollapsed("bluetooth"));
        }
    }

    // click outside closes
    MouseArea {
        anchors.fill: parent
        onClicked: Shell.close()
    }

    Surface {
        id: card

        // control_center.width is at scale 1; the panel grows with the scale
        width: Math.min((win.cfg.width ?? 820) * win.zoom, win.width - win.gap * 2)
        // fit the content, up to control_center.height (or the screen)
        height: Math.min(main.implicitHeight * win.zoom, win.cfg.height ?? Infinity, win.height - win.gap * 2)
        anchors.top: parent.top
        anchors.topMargin: win.gap
        // only the slide is animated, not x: on the first open the window's
        // width goes 0 -> screen width, which would fly the card in from the left
        property real slide: win.wanted ? 0 : 56
        x: win.width - width - win.gap + slide
        opacity: win.wanted ? 1 : 0
        scale: win.wanted ? 1 : 0.985
        transformOrigin: Item.TopRight

        Behavior on slide {
            NumberAnimation {
                duration: Theme.durSlow * 1.2
                easing.type: Theme.springEasing
                easing.overshoot: Theme.springOvershoot * 0.8
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.durNormal
            }
        }

        // swallow clicks so they don't reach the close area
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

            ColumnLayout {
                id: main
                anchors.fill: parent
                spacing: 0

                Header {
                    Layout.fillWidth: true
                }

                // hero sliders
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.bottomMargin: 12
                    spacing: 10

                    HeroSlider {
                        Layout.fillWidth: true
                        Layout.preferredWidth: win.split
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
                    HeroSlider {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1 - win.split
                        implicitHeight: win.cfg.slider_height ?? 40
                        visible: Brightness.available
                        icon: Brightness.icon
                        label: "Brightness"
                        value: Brightness.value
                        onMoved: v => Brightness.set(v)
                        onScrolled: d => Brightness.change(d)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.line
                }

                // two columns (control_center.split = the left one's share)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    SectionColumn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: win.split
                        sections: win.cfg.left ?? ["sound"]
                    }
                    SectionColumn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1 - win.split
                        sections: win.cfg.right ?? ["wifi", "bluetooth", "displays", "quick"]
                    }
                }
            }
        }
    }

    // A scrolling column of sections by id, with a fade while there's more below.
    component SectionColumn: Item {
        id: col
        property var sections: []
        implicitHeight: flick.contentHeight

        Flickable {
            id: flick
            anchors.fill: parent
            clip: true
            contentHeight: stack.implicitHeight + 16
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: stack
                x: 12
                y: 8
                width: flick.width - 24
                spacing: win.cfg.spacing ?? 8

                Repeater {
                    model: col.sections
                    delegate: Loader {
                        required property string modelData
                        Layout.fillWidth: true
                        visible: item?.shown ?? true
                        sourceComponent: ({
                                sound: soundC,
                                wifi: wifiC,
                                bluetooth: btC,
                                displays: displaysC,
                                quick: quickC
                            })[modelData] ?? null
                    }
                }
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 32
            opacity: flick.contentHeight > flick.height + 1 && !flick.atYEnd ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durFast
                }
            }
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: "transparent"
                }
                GradientStop {
                    position: 1
                    color: Theme.popup
                }
            }
        }
    }

    Component {
        id: soundC
        SoundSection {}
    }
    Component {
        id: wifiC
        WifiSection {}
    }
    Component {
        id: btC
        BluetoothSection {}
    }
    Component {
        id: displaysC
        DisplaysSection {}
    }
    Component {
        id: quickC
        QuickSection {}
    }
}
