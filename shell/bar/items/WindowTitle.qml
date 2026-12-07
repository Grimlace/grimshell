import QtQuick
import qs.services
import qs.theme
import qs.components

// Focused window: app icon + title, elided to max_width.
Row {
    id: root

    required property var item
    required property var bar
    readonly property var opts: Object.assign({}, Config.data.window_title ?? {}, item)
    readonly property var win: Niri.focusedWindow
    readonly property bool onThisScreen: {
        const ws = Niri.workspaces.find(w => w.id === win?.workspace_id);
        return !!ws && ws.output === bar?.screen?.name;
    }

    readonly property bool shown: win !== null && onThisScreen
    spacing: 7

    AppIcon {
        visible: root.opts.show_icon !== false
        anchors.verticalCenter: parent.verticalCenter
        appId: root.win?.app_id ?? ""
        size: Theme.barIconSize
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, root.opts.max_width ?? 360)
        text: root.win?.title ?? ""
        elide: Text.ElideRight
        color: Qt.alpha(Theme.barText, 0.75)
        font.family: Theme.fontUi
        font.pixelSize: Theme.barFontSize
    }
}
