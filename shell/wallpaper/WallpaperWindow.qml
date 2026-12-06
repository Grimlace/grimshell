import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme

// The wallpaper: a background-layer surface per monitor with a crossfade.
// It shows a screen-sized copy made once by the daemon (services/ImageCache),
// so startup never decodes the full original.
// With `backdrop: true` it is a second copy for niri's overview backdrop
// (namespace grimshell-backdrop), placed there by a niri layer-rule:
//   layer-rule { match namespace="^grimshell-backdrop$"; place-within-backdrop true; }
PanelWindow {
    id: win

    required property var modelData
    property bool backdrop: false
    screen: modelData

    readonly property string path: Wallpaper.pathFor(modelData.name)
    readonly property real dpr: modelData.devicePixelRatio ?? 1
    // "center" shows the image at its own size, so it needs the original
    readonly property string src: !path ? "" : Wallpaper.fit === "center" ? "file://" + path : ImageCache.url(path, modelData.width * dpr, modelData.height * dpr, true)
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
    property Image front: a
    readonly property Image back: front === a ? b : a
    property bool first: true

    onSrcChanged: show()
    Component.onCompleted: show()
    function show() {
        if (!path) {
            a.source = "";
            b.source = "";
            return;
        }
        if (src === "" || src === front.source.toString())
            return; // still being made, or already showing
        back.source = src;
    }
    function ready(img: Image) {
        if (img !== back || img.source.toString() !== src)
            return;
        img.z = 1;
        front.z = 0;
        img.opacity = 0;
        fade.target = img;
        // at startup appear at once; later, crossfade
        const t0 = Number(Quickshell.env("GRIMSHELL_T0") ?? 0);
        if (first && t0 > 0 && !backdrop)
            console.info(`[timing] wallpaper shown after ${Date.now() - t0} ms`);
        fade.duration = first ? 0 : Wallpaper.transition * Theme.speed;
        first = false;
        fade.restart();
        front = img;
    }
    NumberAnimation {
        id: fade
        property: "opacity"
        from: 0
        to: 1
        easing.type: Easing.InOutQuad
    }

    component Layer: Image {
        anchors.fill: parent
        fillMode: win.fillMode
        asynchronous: true
        cache: false
        smooth: true
        opacity: 0
        // the cached copy is already screen-sized; this only limits "center" originals
        sourceSize: Qt.size(win.modelData.width * win.dpr * 2, win.modelData.height * win.dpr * 2)
        onStatusChanged: {
            if (status === Image.Ready)
                win.ready(this);
            else if (status === Image.Error && source.toString() === win.src && Wallpaper.fit !== "center")
                ImageCache.invalid(win.path, win.modelData.width * win.dpr, win.modelData.height * win.dpr);
        }
    }
    Layer {
        id: a
    }
    Layer {
        id: b
    }
}
