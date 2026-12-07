import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.theme
import qs.components

// Clipboard history from cliphist (needs `wl-paste --watch cliphist store`
// running, e.g. from niri's spawn-at-startup). Click: copy it again;
// right click: delete it from the history. Hidden without cliphist.
Section {
    id: root

    // [{ id, text, image }], newest first
    property var clips: []
    property bool available: false
    readonly property int maxClips: Config.data.control_center?.max_clips ?? 10

    title: "Clipboard"
    summary: clips.length === 0 ? "empty" : `${clips.length === maxClips ? maxClips + "+" : clips.length} items`
    collapsed: Shell.isCollapsed("clipboard")
    onToggleRequested: Shell.toggleCollapsed("clipboard")
    shown: available

    function refresh() {
        list.running = false;
        list.running = true;
    }
    Component.onCompleted: refresh()
    Connections {
        target: Shell
        function onOpenChanged() {
            if (Shell.open === "controlcenter")
                root.refresh();
        }
    }
    onCollapsedChanged: if (!collapsed)
        refresh()

    Process {
        id: list
        command: ["sh", "-c", "command -v cliphist >/dev/null || exit 3; cliphist list | head -n \"$1\"", "grimshell-clips", String(root.maxClips)]
        stdout: StdioCollector {
            onStreamFinished: {
                root.clips = text.split("\n").filter(l => l.includes("\t")).map(l => {
                    const i = l.indexOf("\t");
                    const body = l.slice(i + 1);
                    const img = body.match(/^\[\[ binary data (.*) \]\]$/);
                    return {
                        id: l.slice(0, i),
                        text: img ? img[1] : body.trim(),
                        image: img !== null
                    };
                });
            }
        }
        onExited: code => root.available = code !== 3
    }
    Process {
        id: act
        onExited: root.refresh()
    }
    function copy(c) {
        act.command = ["sh", "-c", "printf '%s\\t\\n' \"$1\" | cliphist decode | wl-copy", "grimshell-clip", c.id];
        act.running = true;
    }
    function remove(c) {
        act.command = ["sh", "-c", "printf '%s\\t\\n' \"$1\" | cliphist delete", "grimshell-clip", c.id];
        act.running = true;
    }

    Text {
        visible: root.clips.length === 0
        Layout.columnSpan: root.columns
        Layout.margins: 8
        text: "Nothing copied yet"
        color: Theme.textFaint
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontSizeSmall
    }

    Repeater {
        model: root.clips
        delegate: ListRow {
            required property var modelData
            required property int index
            Layout.preferredWidth: 1
            icon: modelData.image ? "image" : "content_paste"
            selected: index === 0
            title: modelData.text.replace(/\s+/g, " ")
            subtitle: index === 0 ? "Current" : ""
            onClicked: b => {
                if (b === "right")
                    root.remove(modelData);
                else
                    root.copy(modelData);
            }
        }
    }
}
