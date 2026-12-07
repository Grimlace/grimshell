import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// Control center: a wide panel that slides in from the right under the bar.
// Header (picture, user, actions) · levels and quick settings, always open ·
// the sections two by two, all collapsed each time it opens (an open one
// takes the whole width). Lua:
//   control_center = { width = 820,
//     levels = { "volume", "mic", "brightness" },
//     sections = { "wifi", "bluetooth", "sound", "displays", "clipboard" },
//     start_open = { },  -- sections open when it opens
//     quick = { "dnd", "awake", "airplane", "mic", "dark" } }
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.control_center ?? ({})
    // the levels' share of the width beside quick settings (control_center.split)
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
        flick.contentY = 0;
        Brightness.refresh();
        SystemInfo.refresh();
        Displays.refresh();
    }

    // scan Wi-Fi / Bluetooth only while open
    Connections {
        target: win
        function onWantedChanged() {
            if (win.wanted)
                Shell.resetSections();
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

            Flickable {
                id: flick
                anchors.fill: parent
                contentHeight: main.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: main
                    width: flick.width
                    spacing: 0

                    Header {
                        Layout.fillWidth: true
                    }

                    // always open: levels · quick settings (control_center.split = the levels' share)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 12
                        Layout.rightMargin: 12
                        spacing: win.cfg.spacing ?? 8

                        Section {
                            id: levels
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: win.split
                            title: "Levels"
                            fixed: true

                            Repeater {
                                model: win.cfg.levels ?? ["volume", "mic", "brightness"]
                                delegate: Loader {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.bottomMargin: 6
                                    visible: active
                                    active: ({
                                            volume: true,
                                            mic: Audio.source !== null,
                                            brightness: Brightness.available
                                        })[modelData] ?? false
                                    sourceComponent: ({
                                            volume: volumeC,
                                            mic: micC,
                                            brightness: brightnessC
                                        })[modelData] ?? null
                                }
                            }
                        }
                        QuickSection {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1 - win.split
                        }
                    }

                    // the sections, two by two; an open one takes the whole
                    // width and the rest move down (never leaving a hole)
                    GridLayout {
                        id: grid
                        Layout.fillWidth: true
                        Layout.margins: 12
                        Layout.topMargin: win.cfg.spacing ?? 8
                        columns: 2
                        columnSpacing: win.cfg.spacing ?? 8
                        rowSpacing: win.cfg.spacing ?? 8

                        readonly property var order: win.cfg.sections ?? ["wifi", "bluetooth", "sound", "displays", "clipboard"]
                        // id → { shown, expanded }, kept up to date by the loaders
                        property var states: ({})
                        // which ones span both columns
                        readonly property var wide: {
                            const w = {};
                            let single = null;
                            for (const id of order) {
                                const st = states[id];
                                if (!st || !st.shown)
                                    continue;
                                if (st.expanded) {
                                    if (single)
                                        w[single] = true;
                                    w[id] = true;
                                    single = null;
                                } else if (single) {
                                    single = null;
                                } else {
                                    single = id;
                                }
                            }
                            if (single)
                                w[single] = true;
                            return w;
                        }

                        Repeater {
                            model: grid.order
                            delegate: Loader {
                                id: slot
                                required property string modelData
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                Layout.columnSpan: grid.wide[modelData] ? 2 : 1
                                visible: item?.shown ?? false
                                sourceComponent: ({
                                        wifi: wifiC,
                                        bluetooth: btC,
                                        sound: soundC,
                                        displays: displaysC,
                                        clipboard: clipC
                                    })[modelData] ?? null
                                function report() {
                                    grid.states = Object.assign({}, grid.states, {
                                        [modelData]: {
                                            shown: item?.shown ?? false,
                                            expanded: item?.expanded ?? false
                                        }
                                    });
                                }
                                onLoaded: report()
                                Connections {
                                    target: slot.item
                                    ignoreUnknownSignals: true
                                    function onShownChanged() {
                                        slot.report();
                                    }
                                    function onExpandedChanged() {
                                        slot.report();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: volumeC
        HeroSlider {
            implicitHeight: win.cfg.slider_height ?? 40
            icon: Audio.icon
            label: "Output"
            value: Audio.volume / Math.max(1, Audio.maxVolume)
            muted: Audio.muted
            valueText: Audio.muted ? "muted" : `${Math.round(Audio.volume * 100)}%`
            onMoved: v => Audio.setVolume(v * Math.max(1, Audio.maxVolume))
            onScrolled: d => Audio.changeVolume(d)
            onMiddleClicked: Audio.toggleMute()
            onIconClicked: Audio.toggleMute()
        }
    }
    Component {
        id: micC
        HeroSlider {
            implicitHeight: win.cfg.slider_height ?? 40
            icon: Audio.micMuted ? "mic_off" : "mic"
            label: "Input"
            value: Audio.micVolume
            muted: Audio.micMuted
            valueText: Audio.micMuted ? "muted" : `${Math.round(Audio.micVolume * 100)}%`
            onMoved: v => Audio.setMicVolume(v)
            onScrolled: d => Audio.setMicVolume(Audio.micVolume + d * Audio.step)
            onMiddleClicked: Audio.toggleMicMute()
            onIconClicked: Audio.toggleMicMute()
        }
    }
    Component {
        id: brightnessC
        HeroSlider {
            implicitHeight: win.cfg.slider_height ?? 40
            icon: Brightness.icon
            label: "Brightness"
            value: Brightness.value
            onMoved: v => Brightness.set(v)
            onScrolled: d => Brightness.change(d)
        }
    }
    Component {
        id: clipC
        ClipboardSection {
            columns: 2
        }
    }
    Component {
        id: soundC
        SoundSection {
            columns: 2
        }
    }
    Component {
        id: wifiC
        WifiSection {
            columns: 2
        }
    }
    Component {
        id: btC
        BluetoothSection {
            columns: 2
        }
    }
    Component {
        id: displaysC
        DisplaysSection {}
    }
}
