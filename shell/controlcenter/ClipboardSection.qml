import QtQuick
import QtQuick.Controls.Basic as QQC
import QtQuick.Layouts
import qs.services
import qs.theme
import qs.components

// Recent clipboard history (services/Clipboard, cliphist), filtered by kind
// (all · text · links · files · images) and by what it says. Click: copy it
// again; right click: delete it from the history.
Section {
    id: root

    readonly property int maxClips: Config.data.control_center?.max_clips ?? 10
    property string kind: "all"
    property string query: ""

    function kindOf(e): string {
        if (e.image)
            return "images";
        const t = e.text.trim();
        if (/^(file:\/\/|\/|~\/)\S*$/.test(t.split("\n")[0]))
            return "files";
        if (/^(https?|ftp):\/\/\S+$/i.test(t) || /^www\.\S+$/i.test(t))
            return "links";
        return "text";
    }
    readonly property var clips: {
        const q = query.trim().toLowerCase();
        return Clipboard.entries.filter(e => (kind === "all" || kindOf(e) === kind) && (q === "" || e.text.toLowerCase().includes(q))).slice(0, maxClips);
    }

    title: "Clipboard"
    summary: Clipboard.entries.length === 0 ? "empty" : `${Clipboard.entries.length} items`
    collapsed: Shell.isCollapsed("clipboard")
    onToggleRequested: Shell.toggleCollapsed("clipboard")
    shown: Clipboard.enabled

    Connections {
        target: Shell
        function onOpenChanged() {
            if (Shell.open === "controlcenter")
                Clipboard.refresh();
            else if (Shell.open === "") {
                root.query = "";
                root.kind = "all";
            }
        }
    }
    onCollapsedChanged: if (!collapsed)
        Clipboard.refresh()

    // kind · search
    RowLayout {
        Layout.columnSpan: root.columns
        Layout.fillWidth: true
        Layout.margins: 4
        Layout.bottomMargin: 6
        spacing: 8

        Segmented {
            Layout.fillWidth: true
            Layout.preferredWidth: 3
            options: [
                {
                    key: "all",
                    label: "All"
                },
                {
                    key: "text",
                    label: "Text"
                },
                {
                    key: "links",
                    label: "Links"
                },
                {
                    key: "files",
                    label: "Files"
                },
                {
                    key: "images",
                    label: "Images"
                }
            ]
            current: root.kind
            onPicked: key => root.kind = key
        }
        QQC.TextField {
            id: search
            Layout.fillWidth: true
            Layout.preferredWidth: 2
            implicitHeight: 32
            text: root.query
            onTextEdited: root.query = text
            placeholderText: "Filter"
            placeholderTextColor: Theme.textFaint
            color: Theme.text
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSizeSmall
            selectionColor: Theme.accentSoft
            leftPadding: 32
            rightPadding: 10
            verticalAlignment: TextInput.AlignVCenter
            Keys.onEscapePressed: event => {
                if (text !== "") {
                    root.query = "";
                    event.accepted = true;
                } else
                    event.accepted = false;
            }
            background: Rectangle {
                radius: Theme.radiusSm + 3
                color: Theme.surface
                border.width: 1
                border.color: search.activeFocus ? Theme.accentLine : "transparent"
                MaterialIcon {
                    x: 9
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "search"
                    size: 16
                    color: Theme.textFaint
                }
            }
        }
    }

    Text {
        visible: root.clips.length === 0
        Layout.columnSpan: root.columns
        Layout.margins: 8
        text: Clipboard.error || (Clipboard.entries.length === 0 ? "Nothing copied yet" : "Nothing matches")
        color: Theme.textFaint
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontSizeSmall
    }

    Repeater {
        model: root.clips
        delegate: ListRow {
            required property var modelData
            readonly property string kind: root.kindOf(modelData)
            readonly property bool current: modelData.id === Clipboard.entries[0]?.id
            Layout.preferredWidth: 1
            icon: ({
                    images: "image",
                    files: "description",
                    links: "link",
                    text: "notes"
                })[kind]
            selected: current
            title: modelData.text.replace(/\s+/g, " ")
            subtitle: current ? "Current" : ""
            onClicked: b => b === "right" ? Clipboard.remove(modelData) : Clipboard.copy(modelData)
        }
    }
}
