import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import Quickshell.Services.Mpris
import qs.services
import qs.theme
import qs.components

// Media tab: the current player (art, seekable progress, controls, player
// switcher) and per-app volume.
Item {
    id: page

    readonly property var p: Media.player
    readonly property real len: p && p.lengthSupported ? p.length : 0
    readonly property real pos: p && p.positionSupported ? p.position : 0

    function time(s: real): string {
        if (!(s >= 0) || !isFinite(s))
            return "–:––";
        s = Math.floor(s);
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = s % 60;
        return (h > 0 ? `${h}:${String(m).padStart(2, "0")}` : `${m}`) + `:${String(sec).padStart(2, "0")}`;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        anchors.topMargin: 18
        anchors.bottomMargin: 8
        spacing: 0

        // ---- now playing
        RowLayout {
            Layout.fillWidth: true
            spacing: 20
            visible: Media.active

            ClippingRectangle {
                implicitWidth: 132
                implicitHeight: 132
                radius: Theme.radiusLg
                color: Theme.surface
                Image {
                    anchors.fill: parent
                    source: Media.art
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(264, 264)
                    visible: status === Image.Ready
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    visible: Media.art === ""
                    icon: "music_note"
                    size: 44
                    color: Theme.textFaint
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.p?.raise()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                // player switcher
                Row {
                    visible: Media.players.length > 1
                    spacing: 6
                    Layout.bottomMargin: 6
                    Repeater {
                        model: Media.players
                        delegate: Rectangle {
                            id: chip
                            required property var modelData
                            readonly property bool current: modelData === Media.player
                            implicitWidth: chipText.implicitWidth + 18
                            implicitHeight: 22
                            radius: 11
                            color: current ? Theme.accentSoft : chipMouse.containsMouse ? Theme.hover : "transparent"
                            border.width: 1
                            border.color: current ? Theme.accentLine : Theme.frame
                            Text {
                                id: chipText
                                anchors.centerIn: parent
                                text: chip.modelData.identity
                                color: chip.current ? Theme.text : Theme.textMuted
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontSizeTiny + 1
                            }
                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Media.pinned = chip.modelData.dbusName
                            }
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: Media.title
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize + 5
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true
                    text: [Media.artist, page.p?.trackAlbum ?? ""].filter(s => s).join(" · ") || Media.app
                    elide: Text.ElideRight
                    color: Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize - 0.5
                }

                // progress: click or drag to seek
                Item {
                    id: bar
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    implicitHeight: 14
                    readonly property bool seekable: !!page.p?.canSeek && page.len > 0
                    property real dragFrac: -1
                    readonly property real frac: dragFrac >= 0 ? dragFrac : page.len > 0 ? Math.min(1, page.pos / page.len) : 0
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: seekMouse.containsMouse ? 6 : 4
                        radius: height / 2
                        color: Theme.track
                        Behavior on height {
                            NumberAnimation {
                                duration: Theme.durFast
                            }
                        }
                        Rectangle {
                            width: parent.width * bar.frac
                            height: parent.height
                            radius: height / 2
                            color: Theme.primary
                        }
                    }
                    MouseArea {
                        id: seekMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: bar.seekable
                        cursorShape: bar.seekable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        function at(x) {
                            return Math.max(0, Math.min(1, x / width));
                        }
                        onPressed: e => bar.dragFrac = at(e.x)
                        onPositionChanged: e => {
                            if (pressed)
                                bar.dragFrac = at(e.x);
                        }
                        onReleased: e => {
                            page.p.position = at(e.x) * page.len;
                            bar.dragFrac = -1;
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: page.time(bar.frac * page.len)
                        color: Theme.textFaint
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny + 0.5
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Text {
                        text: page.len > 0 ? page.time(page.len) : ""
                        color: Theme.textFaint
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny + 0.5
                    }
                }

                // controls
                Row {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 2
                    spacing: 6
                    IconButton {
                        framed: false
                        size: 34
                        icon: "shuffle"
                        visible: page.p?.shuffleSupported ?? false
                        active: page.p?.shuffle ?? false
                        onClicked: page.p.shuffle = !page.p.shuffle
                    }
                    IconButton {
                        framed: false
                        size: 34
                        iconSize: 22
                        icon: "skip_previous"
                        onClicked: Media.previous()
                    }
                    Rectangle {
                        width: 44
                        height: 44
                        radius: 22
                        color: playMouse.pressed ? Qt.darker(Theme.primary, 1.15) : Theme.primary
                        MaterialIcon {
                            anchors.centerIn: parent
                            icon: Media.playing ? "pause" : "play_arrow"
                            filled: true
                            size: 26
                            color: Theme.onPrimary
                        }
                        MouseArea {
                            id: playMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Media.toggle()
                        }
                    }
                    IconButton {
                        framed: false
                        size: 34
                        iconSize: 22
                        icon: "skip_next"
                        onClicked: Media.next()
                    }
                    IconButton {
                        framed: false
                        size: 34
                        visible: page.p?.loopSupported ?? false
                        icon: page.p?.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
                        active: (page.p?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                        onClicked: page.p.loopState = ({
                                [MprisLoopState.None]: MprisLoopState.Playlist,
                                [MprisLoopState.Playlist]: MprisLoopState.Track,
                                [MprisLoopState.Track]: MprisLoopState.None
                            })[page.p.loopState]
                    }
                }
            }
        }

        // nothing playing
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 132
            visible: !Media.active
            spacing: 14
            MaterialIcon {
                icon: "music_off"
                size: 34
                color: Theme.textFaint
            }
            Column {
                Text {
                    text: "Nothing playing"
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "Players that support MPRIS show up here."
                    color: Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                }
            }
        }

        // ---- per-app volume
        Text {
            Layout.topMargin: 18
            Layout.bottomMargin: 4
            text: "APP VOLUME"
            color: Theme.textMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny + 0.5
            font.weight: Font.DemiBold
            font.letterSpacing: 1
        }
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: Audio.streams
            boundsBehavior: Flickable.StopAtBounds
            delegate: VolumeRow {
                required property var modelData
                width: ListView.view.width
                node: modelData
                label: Audio.nodeName(modelData)
                detail: Audio.streamDetail(modelData)
                appIcon: Audio.streamIcon(modelData)
            }
            Text {
                visible: parent.count === 0
                x: 8
                y: 6
                text: "No application is playing audio"
                color: Theme.textFaint
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
}
