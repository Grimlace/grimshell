import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// Clipboard history (cliphist). From the bar button it drops down under it;
// from a keybind (grimshell ipc clipboard toggle) it opens near the top middle.
// Type to filter · ↑/↓ · Enter copies it back · Shift+Delete forgets it · Esc.
// Click: copy · right click: forget.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.clipboard ?? ({})
    readonly property bool wanted: Shell.isOpen("clipboard", modelData)
    property var origin: null
    readonly property bool dropdown: origin !== null
    readonly property real gap: Config.bar.margin + 8
    readonly property real barSpace: Config.bar.height + Config.bar.margin

    property string query: ""
    readonly property var shown: {
        const q = query.trim().toLowerCase();
        return q ? Clipboard.entries.filter(e => e.text.toLowerCase().includes(q)) : Clipboard.entries;
    }
    property int current: 0

    onWantedChanged: if (wanted) {
        origin = Shell.origin;
        query = "";
        current = 0;
        Clipboard.refresh();
        input.forceActiveFocus();
    }
    onShownChanged: current = Math.min(current, Math.max(0, shown.length - 1))

    function pick(e) {
        if (!e)
            return;
        Clipboard.copy(e);
        Shell.close();
    }

    visible: wanted || card.opacity > 0.01
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "grimshell-clipboard"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.close()
    }

    readonly property real restX: dropdown ? Math.max(gap, Math.min(width - card.width - gap, origin.x + origin.w / 2 - card.width / 2)) : (width - card.width) / 2
    readonly property real restY: !dropdown ? height * 0.18 : origin.bottom ? height - barSpace - gap / 2 - card.height : barSpace + gap / 2

    Surface {
        id: card
        width: Math.min(win.cfg.width ?? 440, win.width - win.gap * 2)
        height: Math.min(body.implicitHeight, win.height - win.barSpace - win.gap * 2)
        x: win.restX
        y: win.restY + (win.wanted ? 0 : (win.dropdown && win.origin.bottom ? 16 : -16))
        opacity: win.wanted ? 1 : 0
        Behavior on y {
            NumberAnimation {
                duration: Theme.durSlow
                easing.type: Theme.springEasing
                easing.overshoot: Theme.springOvershoot * 0.6
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 0

            // ---- search + clear
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 12
                Layout.bottomMargin: 8
                spacing: 8
                MaterialIcon {
                    icon: "content_paste_search"
                    size: 18
                    color: Theme.textMuted
                }
                TextInput {
                    id: input
                    Layout.fillWidth: true
                    text: win.query
                    onTextEdited: win.query = text
                    color: Theme.text
                    selectionColor: Theme.accentSoft
                    selectedTextColor: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize
                    clip: true
                    Text {
                        visible: input.text === ""
                        text: "Search clipboard"
                        color: Theme.textFaint
                        font: input.font
                    }
                    Keys.onEscapePressed: Shell.close()
                    Keys.onUpPressed: win.current = Math.max(0, win.current - 1)
                    Keys.onDownPressed: win.current = Math.min(win.shown.length - 1, win.current + 1)
                    Keys.onReturnPressed: win.pick(win.shown[win.current])
                    Keys.onEnterPressed: win.pick(win.shown[win.current])
                    Keys.onDeletePressed: e => {
                        if (e.modifiers & Qt.ShiftModifier && win.shown[win.current])
                            Clipboard.remove(win.shown[win.current]);
                        else
                            e.accepted = false;
                    }
                }
                IconButton {
                    visible: Clipboard.entries.length > 0
                    framed: false
                    size: 26
                    iconSize: 16
                    icon: "delete_sweep"
                    tooltip: "Clear history"
                    onClicked: Clipboard.clear()
                }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.line
            }

            // ---- entries
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight + 12, win.cfg.height ?? 420)
                Layout.minimumHeight: win.shown.length === 0 ? 0 : 50
                visible: win.shown.length > 0
                clip: true
                topMargin: 6
                bottomMargin: 6
                spacing: 2
                model: win.shown
                currentIndex: win.current
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool lit: win.current === index
                    readonly property bool isImage: modelData.image !== ""
                    x: 6
                    width: list.width - 12
                    implicitHeight: isImage ? 76 : Math.min(58, Math.max(34, label.implicitHeight + 16))
                    Component.onCompleted: if (isImage)
                        Clipboard.decodeImage(modelData)

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusSm + 2
                        color: mouse.pressed ? Theme.pressed : row.lit ? Theme.hover : "transparent"
                    }
                    Image {
                        id: thumb
                        visible: row.isImage
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 100
                        height: 62
                        fillMode: Image.PreserveAspectFit
                        horizontalAlignment: Image.AlignLeft
                        asynchronous: true
                        cache: false
                        sourceSize: Qt.size(200, 124)
                        source: row.isImage ? "file://" + Clipboard.imagePath(row.modelData) : ""
                        // the file is written a moment after the row appears
                        Timer {
                            running: row.isImage && thumb.status === Image.Error
                            interval: 300
                            repeat: false
                            onTriggered: {
                                const s = thumb.source;
                                thumb.source = "";
                                thumb.source = s;
                            }
                        }
                    }
                    Text {
                        id: label
                        anchors.left: row.isImage ? thumb.right : parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        text: row.modelData.text.replace(/\s+/g, " ").trim() || " "
                        maximumLineCount: row.isImage ? 1 : 2
                        wrapMode: Text.Wrap
                        elide: Text.ElideRight
                        color: row.isImage ? Theme.textMuted : Theme.text
                        font.family: row.isImage ? Theme.fontMono : Theme.fontUi
                        font.pixelSize: row.isImage ? Theme.fontSizeSmall : Theme.fontSize - 0.5
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: if (containsMouse)
                            win.current = row.index
                        onClicked: e => e.button === Qt.RightButton ? Clipboard.remove(row.modelData) : win.pick(row.modelData)
                    }
                }
            }

            // ---- empty / error
            Text {
                visible: win.shown.length === 0
                Layout.fillWidth: true
                Layout.margins: 18
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: Clipboard.error || (win.query ? "Nothing matches" : "Nothing copied yet")
                color: Clipboard.error ? Theme.warning : Theme.textFaint
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.line
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 7
                Layout.bottomMargin: 8
                text: "⏎ copy     ⇧⌦ forget     esc close"
                color: Theme.textFaint
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny + 1
            }
        }
    }
}
