import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.theme
import qs.components

// Sound: sub-sections now playing · applications · output · input
// (order/subset from control_center.sound).
Section {
    id: root

    readonly property var parts: Config.data.control_center?.sound ?? ["now_playing", "apps", "output", "input"]

    title: "Sound"
    summary: [Audio.nodeName(Audio.sink), Audio.muted ? "muted" : `${Math.round(Audio.volume * 100)}%`, Media.playing ? "playing" : ""].filter(s => s).join(" · ")
    collapsed: Shell.isCollapsed("sound")
    onToggleRequested: Shell.toggleCollapsed("sound")

    Repeater {
        model: root.parts
        delegate: Loader {
            required property string modelData
            Layout.fillWidth: true
            visible: item?.shown ?? true
            sourceComponent: ({
                    now_playing: nowPlaying,
                    apps: apps,
                    output: output,
                    input: input
                })[modelData] ?? null
        }
    }

    Component {
        id: nowPlaying
        Section {
            nested: true
            shown: Media.active
            title: "Now playing"
            summary: [Media.title, Media.app].filter(s => s).join(" · ")
            collapsed: Shell.isCollapsed("sound.now_playing")
            onToggleRequested: Shell.toggleCollapsed("sound.now_playing")
            MediaCard {
                Layout.fillWidth: true
                Layout.bottomMargin: 4
            }
        }
    }

    Component {
        id: apps
        Section {
            nested: true
            title: "Applications"
            summary: Audio.streams.length === 0 ? "none" : `${Audio.streams.length} playing`
            collapsed: Shell.isCollapsed("sound.apps")
            onToggleRequested: Shell.toggleCollapsed("sound.apps")

            Text {
                visible: Audio.streams.length === 0
                Layout.margins: 8
                text: "No application is playing audio"
                color: Theme.textFaint
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }
            Repeater {
                model: Audio.streams
                delegate: VolumeRow {
                    required property var modelData
                    node: modelData
                    label: Audio.nodeName(modelData)
                    appIcon: Audio.streamIcon(modelData)
                }
            }
        }
    }

    Component {
        id: output
        Section {
            nested: true
            title: "Output"
            summary: Audio.nodeName(Audio.sink)
            collapsed: Shell.isCollapsed("sound.output")
            onToggleRequested: Shell.toggleCollapsed("sound.output")
            Repeater {
                model: Audio.sinks
                delegate: ListRow {
                    required property var modelData
                    readonly property bool isDefault: modelData === Audio.sink
                    selected: isDefault
                    icon: isDefault ? "radio_button_checked" : "radio_button_unchecked"
                    title: Audio.nodeName(modelData)
                    subtitle: Audio.nodeDetail(modelData)
                    meta: isDefault ? `${Math.round(Audio.volume * 100)}%` : ""
                    onClicked: Audio.setDefaultSink(modelData)
                }
            }
        }
    }

    Component {
        id: input
        Section {
            nested: true
            title: "Input"
            summary: [Audio.nodeName(Audio.source), Audio.micMuted ? "muted" : `${Math.round(Audio.micVolume * 100)}%`].filter(s => s).join(" · ")
            collapsed: Shell.isCollapsed("sound.input")
            onToggleRequested: Shell.toggleCollapsed("sound.input")
            VolumeRow {
                visible: Audio.source !== null
                node: Audio.source
                label: "Mic"
                materialIcon: Audio.micMuted ? "mic_off" : "mic"
            }
            Repeater {
                model: Audio.sources
                delegate: ListRow {
                    required property var modelData
                    readonly property bool isDefault: modelData === Audio.source
                    selected: isDefault
                    icon: isDefault ? "radio_button_checked" : "radio_button_unchecked"
                    title: Audio.nodeName(modelData)
                    subtitle: Audio.nodeDetail(modelData)
                    onClicked: Audio.setDefaultSource(modelData)
                }
            }
        }
    }

    // icon (click: mute) · name · slider · value
    component VolumeRow: Item {
        id: row
        property var node
        property string label
        property string appIcon
        property string materialIcon
        readonly property real vol: node?.audio?.volume ?? 0
        readonly property bool isMuted: node?.audio?.muted ?? false

        Layout.fillWidth: true
        implicitHeight: 34

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusSm + 1
            color: hover.hovered ? Theme.hover : "transparent"
        }
        HoverHandler {
            id: hover
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 10

            Item {
                implicitWidth: 20
                implicitHeight: 20
                AppIcon {
                    anchors.centerIn: parent
                    visible: row.materialIcon === ""
                    appId: row.appIcon
                    size: 18
                    opacity: row.isMuted ? 0.35 : 1
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    visible: row.materialIcon !== ""
                    icon: row.materialIcon
                    size: 18
                    color: row.isMuted ? Theme.error : Theme.ink
                }
                MaterialIcon {
                    // muted badge over app icons
                    visible: row.materialIcon === "" && row.isMuted
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: -3
                    icon: "volume_off"
                    size: 11
                    color: Theme.error
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Audio.toggleNodeMute(row.node)
                }
            }
            Text {
                Layout.preferredWidth: 74
                text: row.label
                elide: Text.ElideRight
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize - 0.5
            }
            Slider {
                Layout.fillWidth: true
                value: row.vol / Math.max(1, Audio.maxVolume)
                muted: row.isMuted
                onMoved: v => Audio.setNodeVolume(row.node, v * Math.max(1, Audio.maxVolume))
                onScrolled: d => Audio.setNodeVolume(row.node, row.vol + d * Audio.step)
            }
            Text {
                Layout.preferredWidth: 24
                horizontalAlignment: Text.AlignRight
                text: Math.round(row.vol * 100)
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny + 1
            }
        }
    }
}
