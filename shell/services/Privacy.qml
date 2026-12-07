pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// What's recording you, from Pipewire's links: an app reading a microphone,
// a camera, or the screen (screen sharing / recording through the portal).
// Each list holds the app names.
Singleton {
    id: root

    readonly property var groups: Pipewire.linkGroups?.values ?? []
    function appOf(n): string {
        const p = n?.properties ?? {};
        return p["application.name"] || p["node.description"] || p["node.name"] || n?.description || n?.name || "";
    }
    function unique(list): var {
        return list.filter((v, i) => v && list.indexOf(v) === i);
    }

    // a microphone (not a sink monitor) feeding an app's capture stream
    readonly property var micGroups: groups.filter(g => g.source?.type === PwNodeType.AudioSource && g.target?.isStream)
    // a video source feeding an app's stream: a camera device, else the screen
    readonly property var videoGroups: groups.filter(g => g.source?.type === PwNodeType.VideoSource && g.target?.isStream)
    function isCamera(n): bool {
        const p = n?.properties ?? {};
        return !!p["device.api"] || p["media.role"] === "Camera" || /v4l2|libcamera|camera/i.test(n?.name ?? "");
    }

    readonly property var mic: unique(micGroups.map(g => appOf(g.target)))
    readonly property var camera: unique(videoGroups.filter(g => isCamera(g.source)).map(g => appOf(g.target)))
    readonly property var screen: unique(videoGroups.filter(g => !isCamera(g.source)).map(g => appOf(g.target)))
    readonly property bool active: mic.length > 0 || camera.length > 0 || screen.length > 0

    // properties (app names, camera or not) are only filled for bound nodes
    PwObjectTracker {
        objects: root.micGroups.concat(root.videoGroups).reduce((a, g) => a.concat([g.source, g.target]), [])
    }
}
