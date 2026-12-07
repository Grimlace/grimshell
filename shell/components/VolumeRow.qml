import QtQuick
import QtQuick.Layouts
import qs.services
import qs.theme

// A volume row: icon (click: mute) · name · slider · value.
// node: a Pipewire node; appIcon (desktop id) or materialIcon.
Item {
    id: row
    property var node
    property string label
    property string detail // second line, e.g. what a stream plays
    property string appIcon
    property string materialIcon
    readonly property real vol: node?.audio?.volume ?? 0
    readonly property bool isMuted: node?.audio?.muted ?? false

    Layout.fillWidth: true
    implicitHeight: detail !== "" ? 40 : 34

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
        ColumnLayout {
            Layout.preferredWidth: row.detail !== "" ? Math.max(74, Math.min(180, row.width * 0.34)) : 74
            spacing: 0
            Text {
                Layout.fillWidth: true
                text: row.label
                elide: Text.ElideRight
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize - 0.5
            }
            Text {
                Layout.fillWidth: true
                visible: row.detail !== ""
                text: row.detail
                elide: Text.ElideRight
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeTiny + 1
            }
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
