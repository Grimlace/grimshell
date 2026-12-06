import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.services
import qs.theme
import qs.components

// Current MPRIS player: art · title/artist · progress · prev/play/next.
// Click art: raise the player; right click: next player; wheel: seek ±5 s.
Rectangle {
    id: root

    implicitHeight: 76
    radius: Theme.radiusMd
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop {
            position: 0
            color: Qt.alpha(Theme.surface, 0.9)
        }
        GradientStop {
            position: 1
            color: Qt.alpha(Theme.surface, 0.4)
        }
    }
    border.width: 1
    border.color: Qt.alpha(Theme.text, 0.04)

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: Media.cycle()
        onWheel: w => Media.seekBy(w.angleDelta.y > 0 ? 5 : -5)
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 12

        ClippingRectangle {
            implicitWidth: 52
            implicitHeight: 52
            radius: Theme.radiusSm + 3
            color: Theme.surfaceHigh
            Image {
                anchors.fill: parent
                source: Media.art
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(104, 104)
                visible: status === Image.Ready
            }
            MaterialIcon {
                anchors.centerIn: parent
                visible: Media.art === ""
                icon: "music_note"
                size: 22
                color: Theme.textMuted
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Media.player?.raise()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: Media.title
                elide: Text.ElideRight
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize
                font.weight: Font.DemiBold
            }
            Text {
                Layout.fillWidth: true
                text: [Media.artist, Media.app].filter(s => s).join(" · ")
                elide: Text.ElideRight
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 6
                implicitHeight: 3
                radius: 1.5
                color: Theme.track
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, Media.progress))
                    height: parent.height
                    radius: 1.5
                    color: Theme.trackFill
                }
            }
        }

        Row {
            spacing: 2
            IconButton {
                framed: false
                size: 30
                icon: "skip_previous"
                onClicked: Media.previous()
            }
            IconButton {
                framed: false
                size: 30
                icon: Media.playing ? "pause" : "play_arrow"
                filled: true
                onClicked: Media.toggle()
            }
            IconButton {
                framed: false
                size: 30
                icon: "skip_next"
                onClicked: Media.next()
            }
        }
    }
}
