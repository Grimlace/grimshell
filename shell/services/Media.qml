pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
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

    // The player's own audio stream (its per-app volume), matched by name:
    // MPRIS identity / desktop entry vs Pipewire's application.name / binary.
    readonly property var stream: {
        if (!player)
            return null;
        const want = [player.identity, player.desktopEntry, player.dbusName?.split(".").pop()].filter(s => s).map(s => s.toLowerCase().split(".").pop());
        const named = n => {
            const p = n.properties ?? {};
            const app = Audio.streamApp(n);
            return [p["application.name"], p["application.process.binary"], p["application.id"], p["node.name"], app.name, app.id].filter(s => s).map(s => String(s).toLowerCase());
        };
        const streams = Audio.streams;
        return streams.find(n => named(n).some(a => want.includes(a))) ?? streams.find(n => named(n).some(a => want.some(w => a.includes(w) || w.includes(a)))) ?? null;
    }
    // volume to show: the stream's, else MPRIS volume when the player has one
    readonly property bool hasVolume: stream !== null || (player?.volumeSupported ?? false)
    readonly property real volume: stream?.audio?.volume ?? player?.volume ?? 0
    function setVolume(v: real) {
        if (stream)
            Audio.setNodeVolume(stream, v);
        else if (player?.volumeSupported && player?.canControl)
            player.volume = Math.max(0, Math.min(1, v));
    }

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

    // qs ipc call media playPause | next | previous | stop | cycle | get
    IpcHandler {
        target: "media"

        function playPause(): void {
            root.toggle();
        }
        function next(): void {
            root.next();
        }
        function previous(): void {
            root.previous();
        }
        function stop(): void {
            root.player?.stop();
        }
        function cycle(): void {
            root.cycle();
        }
        function get(): string {
            return root.active ? `${root.playing ? "playing" : "paused"}: ${[root.title, root.artist].filter(s => s).join(" - ")} (${root.app})` : "no player";
        }
    }

    // position is only updated when asked; tick while something plays
    FrameAnimation {
        running: root.playing
        onTriggered: root.player?.positionChanged()
    }
}
