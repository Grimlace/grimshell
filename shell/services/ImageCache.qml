pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen-sized / thumbnail copies of images, made and cached by the daemon
// (grimshell/src/images.rs). Bind to url(path, w, h): a file:// URL to the
// copy (or to the original if that is small already), "" while it is made
// for the first time.
//
// Resolved copies are remembered in images.json, so after a restart the
// wallpaper is on screen in the first frame; the daemon is still asked, and a
// changed original (new mtime) swaps in its new copy.
Singleton {
    id: root

    property var files: ({})     // "path|WxH" -> file
    property var confirmed: ({}) // keys asked of the daemon this session

    function url(path: string, w: int, h: int, priority: bool): string {
        if (!path)
            return "";
        const k = `${path}|${Math.round(w)}x${Math.round(h)}`;
        if (!confirmed[k]) {
            confirmed[k] = true;
            // not from inside the binding that called us
            Qt.callLater(() => Config.send({
                    type: "image",
                    id: k,
                    path: path,
                    width: Math.round(w),
                    height: Math.round(h),
                    priority: priority ?? false
                }));
        }
        const f = files[k];
        return f !== undefined ? "file://" + f : "";
    }
    // a remembered copy failed to load (deleted cache): forget it and ask again
    function invalid(path: string, w: int, h: int) {
        const k = `${path}|${Math.round(w)}x${Math.round(h)}`;
        if (files[k] === undefined)
            return;
        const f = Object.assign({}, files);
        delete f[k];
        files = f;
        confirmed[k] = false;
    }

    Connections {
        target: Config
        function onImageReady(msg) {
            if (root.files[msg.id] === msg.file)
                return;
            root.files = Object.assign({}, root.files, { [msg.id]: msg.file });
            save.restart();
        }
    }

    FileView {
        id: store
        path: Config.cacheDir + "/images.json"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            files = JSON.parse(store.text()) ?? {};
        } catch (e) {
            files = {};
        }
    }
    Timer {
        id: save
        interval: 2000
        onTriggered: store.setText(JSON.stringify(root.files))
    }
}
