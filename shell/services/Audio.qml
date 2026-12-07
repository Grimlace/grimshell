pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris

// PipeWire: default output/input, device lists and per-app playback streams.
// Lua: audio = { max_volume = 1.0, step = 0.05, feedback = true, feedback_sound = nil }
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

    // Human names. Streams: the app (from its .desktop entry when one is
    // found); devices: their description.
    function nodeName(n): string {
        if (!n)
            return "";
        if (n.isStream)
            return streamApp(n).name;
        return n.description || n.nickname || n.name;
    }

    // Names that say nothing about the app: the ALSA / Pulse compatibility
    // layers ("PipeWire ALSA [helium]", "ALSA plug-in [mpv]") and stock
    // stream titles ("Playback", "audio stream" …).
    readonly property var genericNames: ["pipewire", "pipewire alsa", "alsa plug-in", "alsa", "pulseaudio", "playback", "audio stream", "audiostream", "output", "sound", "webrtc voiceengine", "speech-dispatcher", "default", "simple dmix", "audio", "media", "stream"]
    function isGeneric(s): bool {
        const t = String(s ?? "").trim().toLowerCase();
        return t === "" || genericNames.includes(t) || /^(pipewire|alsa|pulseaudio)\b.*\[.*\]$/.test(t) || /^alsa playback$/.test(t);
    }
    // "PipeWire ALSA [helium]" -> "helium"
    function bracketed(s): string {
        const m = /\[([^\]]+)\]\s*$/.exec(String(s ?? ""));
        return m ? m[1] : "";
    }
    // Best guess at which app a stream belongs to: { name, icon, id }.
    function streamApp(n) {
        const p = n?.properties ?? {};
        const appName = p["application.name"] ?? "";
        const ids = [p["pipewire.access.portal.app_id"], p["application.id"], p["application.process.binary"], bracketed(appName), bracketed(p["node.name"]), isGeneric(appName) ? "" : appName, p["application.icon-name"]].filter(s => s && String(s).trim() !== "").map(s => String(s));
        let entry = null;
        for (const id of ids) {
            entry = DesktopEntries.heuristicLookup(id) ?? DesktopEntries.byId(id.toLowerCase());
            if (entry)
                break;
        }
        const raw = !isGeneric(appName) ? appName : (ids[0] ?? n?.description ?? n?.name ?? "");
        const nice = raw ? raw.charAt(0).toUpperCase() + raw.slice(1) : "Unknown app";
        return {
            name: entry?.name || nice,
            icon: entry?.icon || p["application.icon-name"] || ids[0] || "",
            id: entry?.id || ids[0] || ""
        };
    }
    // Second line for a stream: what it plays. The stream's own title when it
    // has a real one (Firefox: the tab), else the app's MPRIS player when it is
    // the only one of that app (Chromium-based browsers, Spotify, mpv …), else
    // a number to tell several streams of one app apart.
    function streamDetail(n): string {
        const p = n?.properties ?? {};
        const app = streamApp(n);
        for (const t of [p["media.title"], p["media.name"]]) {
            if (t && !isGeneric(t) && t !== app.name && t !== p["application.name"])
                return String(t);
        }
        const same = streams.filter(s => streamApp(s).id === app.id);
        const key = x => String(x ?? "").toLowerCase().split(".").pop();
        const want = [app.id, app.name, p["application.process.binary"]].map(key).filter(s => s);
        const players = (Mpris.players?.values ?? []).filter(pl => [pl.desktopEntry, pl.identity, pl.dbusName?.split(".")[3]].map(key).some(k => k && want.some(w => w.includes(k) || k.includes(w))));
        if (same.length === 1 && players.length === 1)
            return players[0].trackTitle || "";
        // as many streams as players (e.g. two videos in one browser): both
        // are created in the same order, so pair them by age
        if (same.length > 1 && same.length === players.length) {
            const t = players[same.slice().sort((x, y) => x.id - y.id).indexOf(n)]?.trackTitle;
            if (t)
                return t;
        }
        if (same.length > 1)
            return `Stream ${same.indexOf(n) + 1} of ${same.length}`;
        return "";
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
        return streamApp(n).icon;
    }

    // A short blip after a volume key, played through the default output at
    // the new level so you hear the change. Presses in quick succession
    // restart it instead of piling up. audio.feedback = false turns it off;
    // audio.feedback_sound = "/path/to/sound.wav|ogg" uses your own.
    readonly property bool feedbackOn: Config.data.audio?.feedback ?? true
    readonly property string customFeedback: {
        const f = Config.data.audio?.feedback_sound ?? "";
        return f.startsWith("~/") ? (Quickshell.env("HOME") ?? "") + f.slice(1) : f;
    }
    // grimshell's own: a ceramic keycap click, four takes so quick repeats
    // don't sound mechanical (never the same one twice in a row)
    property int lastTake: 0
    function feedback() {
        if (!feedbackOn || muted || !sink)
            return;
        let file = customFeedback;
        if (!file) {
            let take = 1 + Math.floor(Math.random() * 4);
            if (take === lastTake)
                take = take % 4 + 1;
            lastTake = take;
            file = Quickshell.shellPath(`assets/sounds/key-${take}.wav`);
        }
        blip.running = false;
        blip.command = ["pw-play", "--media-role", "Notification", file];
        blip.running = true;
    }
    Process {
        id: blip
    }

    // other short UI sounds (assets/sounds/<name>.wav), e.g. plug / unplug
    function playSound(name: string) {
        sfx.running = false;
        sfx.command = ["pw-play", "--media-role", "Notification", Quickshell.shellPath(`assets/sounds/${name}.wav`)];
        sfx.running = true;
    }
    Process {
        id: sfx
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
            root.feedback();
        }
        function down(): void {
            root.changeVolume(-1);
            root.feedback();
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
