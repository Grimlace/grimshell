pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// MPRIS players. `player` is the one shown: the last one picked with cycle(),
// otherwise the one playing, otherwise the first.
Singleton {
    id: root

    readonly property var players: Mpris.players?.values ?? []
    property string pinned: "" // dbusName chosen by the user
    readonly property var player: players.find(p => p.dbusName === pinned) ?? players.find(p => p.isPlaying) ?? players[0] ?? null
    readonly property bool active: player !== null
    readonly property string title: player?.trackTitle || player?.identity || ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string app: player?.identity ?? ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property bool playing: player?.isPlaying ?? false
    readonly property real progress: player && player.lengthSupported && player.length > 0 ? player.position / player.length : 0

    function cycle() {
        if (players.length < 2)
            return;
        const i = players.indexOf(player);
        pinned = players[(i + 1) % players.length].dbusName;
    }
    function toggle() {
        if (player?.canTogglePlaying)
            player.togglePlaying();
    }
    function next() {
        if (player?.canGoNext)
            player.next();
    }
    function previous() {
        if (player?.canGoPrevious)
            player.previous();
    }
    function seekBy(seconds: real) {
        if (player?.canSeek)
            player.position = Math.max(0, player.position + seconds);
    }

    // position is only updated when asked; tick while something plays
    FrameAnimation {
        running: root.playing
        onTriggered: root.player?.positionChanged()
    }
}
