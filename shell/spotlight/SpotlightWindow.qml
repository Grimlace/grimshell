import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// Spotlight: centred input, a quiet category line (All · Apps · Files ·
// Content) and grouped results. ←/→ switch category at the text edges,
// Tab/Shift+Tab always; ↑/↓ select; Enter opens, Shift+Enter opens the folder.
// Lua: spotlight = { width = 640, … } (see services/Search.qml)
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.spotlight ?? ({})
    readonly property bool wanted: Shell.isOpen("spotlight", modelData)
    property int sel: 0
    onSelChanged: list.currentIndex = sel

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
    WlrLayershell.namespace: "grimshell-spotlight"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onWantedChanged: {
        if (wanted) {
            Search.reset();
            sel = firstSelectable();
            list.positionViewAtBeginning();
            input.forceActiveFocus();
        }
    }

    // ------------------------------------------------------------ selection
    function selectable(i: int): bool {
        const r = Search.rows[i];
        return r !== undefined && r.kind !== "header";
    }
    function firstSelectable(): int {
        for (let i = 0; i < Search.rows.length; i++)
            if (selectable(i))
                return i;
        return -1;
    }
    function move(step: int) {
        let i = sel;
        const n = Search.rows.length;
        for (let k = 0; k < n; k++) {
            i = Math.max(0, Math.min(n - 1, i + step));
            if (selectable(i)) {
                sel = i;
                return;
            }
            if (i === 0 || i === n - 1)
                return;
        }
    }
    function switchCategory(step: int) {
        const c = Search.categories;
        Search.category = c[(c.indexOf(Search.category) + step + c.length) % c.length];
    }
    function activate(alt: bool) {
        const row = Search.rows[sel];
        if (!row || row.kind === "header")
            return;
        Search.launch(row, alt);
        Shell.close();
    }
    Connections {
        target: Search
        function onRowsChanged() {
            win.sel = win.firstSelectable();
            // the view resets its own index on model changes; re-apply after it
            Qt.callLater(() => list.currentIndex = win.sel);
        }
    }

    // ------------------------------------------------------------ helpers
    function esc(s: string): string {
        return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }
    // escape + mark (case-insensitive) occurrences of the query
    function mark(text: string): string {
        const q = Search.query.trim();
        const t = String(text ?? "");
        if (!q)
            return esc(t);
        const lower = t.toLowerCase(), ql = q.toLowerCase();
        let out = "", i = 0, j;
        while ((j = lower.indexOf(ql, i)) >= 0) {
            out += esc(t.slice(i, j)) + `<font color="${Theme.primary}">${esc(t.slice(j, j + q.length))}</font>`;
            i = j + q.length;
        }
        return out + esc(t.slice(i));
    }
    function fileIcon(name: string): string {
        const ext = (name.includes(".") ? name.split(".").pop() : "").toLowerCase();
        const groups = {
            image: ["png", "jpg", "jpeg", "gif", "webp", "svg", "bmp", "avif", "heic"],
            picture_as_pdf: ["pdf"],
            movie: ["mp4", "mkv", "webm", "mov", "avi"],
            music_note: ["mp3", "flac", "ogg", "opus", "wav", "m4a"],
            folder_zip: ["zip", "tar", "gz", "xz", "zst", "7z", "rar"],
            code: ["rs", "qml", "js", "ts", "py", "nix", "lua", "kdl", "sh", "nu", "c", "h", "cpp", "go", "zig", "toml", "json", "yaml", "yml", "html", "css"],
            description: ["md", "txt", "org", "rst", "doc", "docx", "odt"],
            table_chart: ["csv", "xls", "xlsx", "ods"]
        };
        for (const icon in groups)
            if (groups[icon].includes(ext))
                return icon;
        return "draft";
    }

    // ------------------------------------------------------------ scene
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.shadow, Theme.dark ? 0.28 : 0.12)
        opacity: win.wanted ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: Shell.close()
        }
    }

    Surface {
        id: card

        width: Math.min(win.cfg.width ?? 640, win.width - 32)
        height: column.implicitHeight
        anchors.horizontalCenter: parent.horizontalCenter
        // centred-ish while empty, glides up once there is a query
        readonly property bool raised: Search.query.trim() !== ""
        readonly property real idleY: win.height * (win.cfg.position ?? 0.4) - 27
        readonly property real raisedY: win.height * (win.cfg.results_position ?? 0.16)
        y: Math.round(Math.max(16, Math.min(raised ? raisedY : idleY, win.height - height - 24)))
        Behavior on y {
            NumberAnimation {
                duration: Theme.durSlow
                easing.type: Theme.easing
            }
        }
        opacity: win.wanted ? 1 : 0
        scale: win.wanted ? 1 : 0.96
        transformOrigin: Item.Top
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.durSlow
                easing.type: Theme.springEasing
                easing.overshoot: Theme.springOvershoot
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: column
            width: parent.width
            spacing: 0

            // ---- input
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                Layout.leftMargin: 18
                Layout.rightMargin: 18
                spacing: 12

                MaterialIcon {
                    icon: "search"
                    size: 22
                    color: Theme.textMuted
                }
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    TextInput {
                        id: input
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        selectionColor: Theme.accentSoft
                        selectedTextColor: Theme.text
                        font.family: Theme.fontUi
                        font.pixelSize: 17
                        clip: true
                        focus: true
                        text: Search.query
                        onTextEdited: Search.query = text

                        Keys.onEscapePressed: Shell.close()
                        Keys.onUpPressed: win.move(-1)
                        Keys.onDownPressed: win.move(1)
                        Keys.onTabPressed: win.switchCategory(1)
                        Keys.onBacktabPressed: win.switchCategory(-1)
                        Keys.onReturnPressed: e => win.activate(e.modifiers & Qt.ShiftModifier)
                        Keys.onEnterPressed: e => win.activate(e.modifiers & Qt.ShiftModifier)
                        Keys.onPressed: e => {
                            const noSel = selectionStart === selectionEnd;
                            if (e.key === Qt.Key_Left && noSel && cursorPosition === 0) {
                                win.switchCategory(-1);
                                e.accepted = true;
                            } else if (e.key === Qt.Key_Right && noSel && cursorPosition === text.length) {
                                win.switchCategory(1);
                                e.accepted = true;
                            } else if (e.key === Qt.Key_PageDown) {
                                win.move(6);
                                e.accepted = true;
                            } else if (e.key === Qt.Key_PageUp) {
                                win.move(-6);
                                e.accepted = true;
                            }
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: ({
                                all: "Search apps, files and content",
                                apps: "Search apps",
                                files: "Search files",
                                content: "Search inside files"
                            })[Search.category]
                        color: Theme.textFaint
                        font: input.font
                    }
                }
                Text {
                    visible: Search.pending || Search.indexing
                    text: Search.indexing ? "indexing…" : "…"
                    color: Theme.textFaint
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny + 1
                }
            }

            // ---- category line
            Item {
                id: cats
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                property real ulX: 0
                property real ulW: 0

                Row {
                    id: catRow
                    anchors.centerIn: parent
                    spacing: 28
                    Repeater {
                        model: Search.categories
                        delegate: Text {
                            id: cat
                            required property string modelData
                            readonly property bool current: Search.category === modelData
                            text: modelData[0].toUpperCase() + modelData.slice(1)
                            color: current ? Theme.text : catMouse.containsMouse ? Theme.textDim : Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            font.letterSpacing: 0.5
                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durNormal
                                }
                            }
                            Binding {
                                when: cat.current
                                target: cats
                                property: "ulX"
                                value: catRow.x + cat.x
                            }
                            Binding {
                                when: cat.current
                                target: cats
                                property: "ulW"
                                value: cat.width
                            }
                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Search.category = cat.modelData;
                                    input.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.line
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    x: cats.ulX
                    width: cats.ulW
                    height: 1.5
                    radius: 1
                    color: Theme.primary
                    Behavior on x {
                        NumberAnimation {
                            duration: Theme.durSlow
                            easing.type: Theme.springEasing
                            easing.overshoot: Theme.springOvershoot
                        }
                    }
                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durSlow
                            easing.type: Theme.springEasing
                            easing.overshoot: Theme.springOvershoot
                        }
                    }
                }
            }

            // ---- results
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight + 12, win.cfg.max_height ?? 440)
                Layout.topMargin: 6
                visible: Search.rows.length > 0
                clip: true
                model: Search.rows
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: Theme.durNormal
                highlightMoveVelocity: -1
                highlightResizeDuration: Theme.durFast
                highlightFollowsCurrentItem: true
                highlight: Item {
                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        radius: Theme.radiusSm + 1
                        color: Theme.selected
                    }
                }

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool header: modelData.kind === "header"
                    readonly property bool current: index === win.sel

                    width: list.width
                    height: header ? 28 : modelData.kind === "content" ? 46 : 42

                    // section header (only in "All")
                    RowLayout {
                        visible: row.header
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        Text {
                            text: (row.modelData.label ?? "").toUpperCase()
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 0.9
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                        Text {
                            text: row.modelData.count ?? ""
                            color: Theme.textFaint
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }
                    }

                    // result
                    RowLayout {
                        visible: !row.header
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        spacing: 12

                        Item {
                            implicitWidth: 24
                            implicitHeight: 24
                            AppIcon {
                                anchors.centerIn: parent
                                visible: row.modelData.kind === "app"
                                appId: row.modelData.entry?.icon || row.modelData.entry?.id || ""
                                size: 22
                            }
                            MaterialIcon {
                                anchors.centerIn: parent
                                visible: row.modelData.kind !== "app"
                                icon: row.modelData.kind === "content" ? "notes" : win.fileIcon(row.modelData.name ?? "")
                                size: 19
                                color: row.current ? Theme.text : Theme.ink
                            }
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                width: parent.width
                                textFormat: Text.StyledText
                                text: row.modelData.kind === "app" ? win.mark(row.modelData.entry?.name ?? "") : row.modelData.kind === "file" ? win.mark(row.modelData.name ?? "") : win.mark(row.modelData.text ?? "")
                                color: Theme.text
                                font.family: row.modelData.kind === "content" ? Theme.fontMono : Theme.fontUi
                                font.pixelSize: row.modelData.kind === "content" ? Theme.fontSizeSmall : Theme.fontSize + 0.5
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: row.modelData.kind === "app" ? (row.modelData.entry?.genericName || row.modelData.entry?.comment || "") : row.modelData.kind === "file" ? (row.modelData.dir ?? "") : `${row.modelData.dir}/${row.modelData.name}:${row.modelData.line}`
                                visible: text !== ""
                                color: Theme.textMuted
                                font.family: row.modelData.kind === "app" ? Theme.fontUi : Theme.fontMono
                                font.pixelSize: Theme.fontSizeTiny + 1
                                elide: row.modelData.kind === "app" ? Text.ElideRight : Text.ElideLeft
                            }
                        }
                        Text {
                            visible: row.current
                            text: "⏎"
                            color: Theme.textFaint
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !row.header
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onEntered: win.sel = row.index
                        onClicked: e => {
                            win.sel = row.index;
                            win.activate(e.button === Qt.MiddleButton || (e.modifiers & Qt.ShiftModifier));
                        }
                    }
                }
            }

            // ---- empty states
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 14
                Layout.bottomMargin: 14
                horizontalAlignment: Text.AlignHCenter
                visible: Search.rows.length === 0
                text: {
                    const q = Search.query.trim();
                    if (q === "")
                        return Search.category === "content" ? "Type at least 3 characters to search inside files" : "Type to search " + (Search.category === "all" ? "everything" : Search.category);
                    if (Search.pending)
                        return "Searching…";
                    if (Search.category === "content" && q.length < 3)
                        return "Type at least 3 characters to search inside files";
                    return "No results";
                }
                color: Theme.textFaint
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }

            // ---- key hints (Genera-style documentation line)
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 6
                implicitHeight: 1
                color: Theme.line
            }
            Row {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 30
                spacing: 16
                Repeater {
                    model: [["↑↓", "select"], ["←→", "category"], ["⏎", "open"], ["⇧⏎", "folder"], ["esc", "close"]]
                    delegate: Row {
                        required property var modelData
                        spacing: 5
                        Rectangle {
                            width: keyText.implicitWidth + 10
                            height: 17
                            radius: 4
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.frameStrong
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                id: keyText
                                anchors.centerIn: parent
                                text: modelData[0]
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }
                        Text {
                            text: modelData[1]
                            color: Theme.textFaint
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }
    }
}
