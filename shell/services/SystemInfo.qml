pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// User, host, uptime, avatar for the control center header. The picture:
// ~/.face, else ~/.face.icon, else AccountsService's (the login screen's).
Singleton {
    id: root

    readonly property string user: Quickshell.env("USER") ?? ""
    readonly property string home: Quickshell.env("HOME") ?? ""
    readonly property string host: hostFile.text().trim()
    property string avatar: ""
    property real uptime: 0 // seconds

    readonly property string uptimeText: {
        const m = Math.floor(uptime / 60), h = Math.floor(m / 60), d = Math.floor(h / 24);
        return d > 0 ? `${d}d ${h % 24}h ${m % 60}m` : h > 0 ? `${h}h ${m % 60}m` : `${m}m`;
    }

    function refresh() {
        uptimeFile.reload();
    }

    FileView {
        id: hostFile
        path: "/proc/sys/kernel/hostname"
    }
    readonly property var faces: [`${home}/.face`, `${home}/.face.icon`, `/var/lib/AccountsService/icons/${user}`]
    property int faceIndex: 0
    FileView {
        id: faceFile
        path: root.faces[root.faceIndex] ?? ""
        printErrors: false
        blockLoading: false
        onLoaded: root.avatar = "file://" + path
        onLoadFailed: {
            root.avatar = "";
            if (root.faceIndex < root.faces.length - 1)
                root.faceIndex++;
        }
    }
    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        onLoaded: root.uptime = Number(text().split(" ")[0]) || 0
    }
}
