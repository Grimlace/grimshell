pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// PipeWire: default output/input, device lists and per-app playback streams.
// Lua: audio = { max_volume = 1.0, step = 0.05 }
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool ready: sink?.ready ?? false
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property real maxVolume: Config.data.audio?.max_volume ?? 1.0
    readonly property real step: Config.data.audio?.step ?? 0.05

    readonly property var nodes: Pipewire.nodes?.values ?? []
    // hardware devices
    readonly property var sinks: nodes.filter(n => n.audio && !n.isStream && n.type === PwNodeType.AudioSink)
    readonly property var sources: nodes.filter(n => n.audio && !n.isStream && n.type === PwNodeType.AudioSource)
    // applications playing audio
    readonly property var streams: nodes.filter(n => n.audio && n.isStream && n.type === PwNodeType.AudioOutStream)

    readonly property string icon: iconFor(volume, muted || !sink)

    function iconFor(v: real, off: bool): string {
        if (off || v <= 0.001)
            return "volume_off";
        return v < 0.34 ? "volume_mute" : v < 0.67 ? "volume_down" : "volume_up";
    }

    // Human names. Streams: the app name; devices: their description.
    function nodeName(n): string {
        if (!n)
            return "";
        const p = n.properties ?? {};
        if (n.isStream)
            return p["application.name"] || n.description || n.name;
        return n.description || n.nickname || n.name;
    }
    // A short second line for devices, e.g. "Bluetooth · A2DP" or "Analog".
    function nodeDetail(n): string {
        const p = n?.properties ?? {};
        const bus = p["device.bus"] ?? (n?.name?.startsWith("bluez") ? "bluetooth" : "");
        const parts = [];
        if (bus)
            parts.push(bus === "bluetooth" ? "Bluetooth" : bus.toUpperCase());
        if (p["device.profile.description"])
            parts.push(p["device.profile.description"]);
        return parts.join(" · ");
    }
    // Icon name to look up in the icon theme for a stream.
    function streamIcon(n): string {
        const p = n?.properties ?? {};
        return p["application.icon-name"] || p["application.process.binary"] || p["application.name"] || "";
    }

    function setVolume(v: real) {
        setNodeVolume(sink, v);
    }
    function changeVolume(direction: int) {
        setVolume(volume + direction * step);
    }
    function toggleMute() {
        toggleNodeMute(sink);
    }
    function setMicVolume(v: real) {
        setNodeVolume(source, v);
    }
    function toggleMicMute() {
        toggleNodeMute(source);
    }
    function setNodeVolume(n, v: real) {
        if (n?.audio) {
            n.audio.muted = false;
            n.audio.volume = Math.max(0, Math.min(maxVolume, v));
        }
    }
    function toggleNodeMute(n) {
        if (n?.audio)
            n.audio.muted = !n.audio.muted;
    }
    function setDefaultSink(n) {
        Pipewire.preferredDefaultAudioSink = n;
    }
    function setDefaultSource(n) {
        Pipewire.preferredDefaultAudioSource = n;
    }

    // qs ipc call audio up | down | mute | set 40 | get
    IpcHandler {
        target: "audio"

        function up(): void {
            root.changeVolume(1);
        }
        function down(): void {
            root.changeVolume(-1);
        }
        function mute(): void {
            root.toggleMute();
        }
        function set(percent: int): void {
            root.setVolume(percent / 100);
        }
        function get(): string {
            return root.muted ? "muted" : `${Math.round(root.volume * 100)}`;
        }
    }

    // qs ipc call mic up | down | mute | set 40 | get
    IpcHandler {
        target: "mic"

        function up(): void {
            root.setMicVolume(root.micVolume + root.step);
            Osd.show("mic");
        }
        function down(): void {
            root.setMicVolume(root.micVolume - root.step);
            Osd.show("mic");
        }
        function mute(): void {
            root.toggleMicMute();
            Osd.show("mic");
        }
        function set(percent: int): void {
            root.setMicVolume(percent / 100);
            Osd.show("mic");
        }
        function get(): string {
            return root.micMuted ? "muted" : `${Math.round(root.micVolume * 100)}`;
        }
    }

    // Keeps the nodes' properties/volumes live.
    PwObjectTracker {
        objects: [root.sink, root.source].concat(root.streams, root.sinks, root.sources)
    }
}
