import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme

// The wallpaper: a background-layer surface per monitor with a crossfade.
// With `backdrop: true` it is a second copy for niri's overview backdrop
// (namespace grimshell-backdrop), placed there by a niri layer-rule:
//   layer-rule { match namespace="^grimshell-backdrop$"; place-within-backdrop true; }
PanelWindow {
    id: win

    required property var modelData
    property bool backdrop: false
    screen: modelData

    readonly property string path: Wallpaper.pathFor(modelData.name)
    readonly property int fillMode: ({
            fill: Image.PreserveAspectCrop,
            fit: Image.PreserveAspectFit,
            center: Image.Pad,
            stretch: Image.Stretch
        })[Wallpaper.fit] ?? Image.PreserveAspectCrop

    visible: Wallpaper.enabled && (!backdrop || (Wallpaper.cfg.backdrop ?? true))
    color: Theme.backgroundDeep
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: backdrop ? "grimshell-backdrop" : "grimshell-wallpaper"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // two layers: the new image loads into the hidden one, then fades in on top
    property int front: 0
    onPathChanged: {
        const back = front === 0 ? b : a;
        if (back.source.toString() === "file://" + path && back.status === Image.Ready) {
            win.swap();
            return;
        }
        back.source = path ? "file://" + path : "";
        if (!path)
            win.swap();
    }
    function swap() {
        const incoming = front === 0 ? b : a, outgoing = front === 0 ? a : b;
        incoming.z = 1;
        outgoing.z = 0;
        incoming.opacity = 0;
        fade.target = incoming;
        fade.restart();
        front = front === 0 ? 1 : 0;
    }
    NumberAnimation {
        id: fade
        property: "opacity"
        from: 0
        to: 1
        duration: Wallpaper.transition * Theme.speed
        easing.type: Easing.InOutQuad
    }

    component Layer: Image {
        anchors.fill: parent
        fillMode: win.fillMode
        asynchronous: true
        cache: false
        smooth: true
        mipmap: true
        // decode near screen size, not the file's full resolution
        sourceSize: Qt.size(win.width * (win.modelData.devicePixelRatio ?? 1), win.height * (win.modelData.devicePixelRatio ?? 1))
    }
    Layer {
        id: a
        Component.onCompleted: source = win.path ? "file://" + win.path : ""
    }
    Layer {
        id: b
        opacity: 0
        onStatusChanged: if (status === Image.Ready && win.front === 0 && source.toString() === "file://" + win.path)
            win.swap()
    }
    Connections {
        target: a
        function onStatusChanged() {
            if (a.status === Image.Ready && win.front === 1 && a.source.toString() === "file://" + win.path)
                win.swap();
        }
    }
}
