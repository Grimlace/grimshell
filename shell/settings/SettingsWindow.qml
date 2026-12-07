import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.theme
import qs.components
import "schema.js" as Schema

// The settings window: categories on the left (with search), the page on the
// right. Every change goes straight to settings.lua (see services/Settings).
// A real window, so niri can tile, float or move it like any other; to float
// it: window-rule { match title="^grimshell settings$"; open-floating true; }
FloatingWindow {
    id: win

    title: "grimshell settings"
    visible: Settings.open
    implicitWidth: 1040
    implicitHeight: 720
    minimumSize: Qt.size(760, 480)
    color: Theme.background

    onVisibleChanged: if (!visible)
        Settings.open = false

    readonly property var page: Schema.pages.find(p => p.id === Settings.page) ?? Schema.pages[0]
    readonly property var results: Schema.search(search.text)
    readonly property bool searching: search.text.trim() !== ""
    // wide window (e.g. fullscreen): sections in two columns
    readonly property bool twoColumns: body.width >= 1280
    readonly property var visibleSections: page.sections.filter(s => Schema.visible(s.when, p => Settings.value(p)))
    readonly property var sectionColumns: {
        const secs = visibleSections;
        if (!twoColumns || secs.length < 2)
            return [secs];
        // keep the order; cut where the left column holds about half the rows
        const w = secs.map(s => s.fields.filter(f => Schema.visible(f.when, p => Settings.value(p))).length + 2);
        const total = w.reduce((a, b) => a + b, 0);
        let acc = 0, cut = 1, best = Infinity;
        for (let i = 0; i < secs.length - 1; i++) {
            acc += w[i];
            const d = Math.abs(total / 2 - acc);
            if (d < best) {
                best = d;
                cut = i + 1;
            }
        }
        return [secs.slice(0, cut), secs.slice(cut)];
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (win.searching)
                search.clear();
            else
                Settings.open = false;
        }

        // ------------------------------------------------------------ sidebar
        Rectangle {
            id: side
            width: 230
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            color: Theme.backgroundAlt

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4

                Text {
                    Layout.leftMargin: 6
                    Layout.topMargin: 6
                    Layout.bottomMargin: 8
                    text: "Settings"
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize + 5
                    font.weight: Font.DemiBold
                }
                Input {
                    id: search
                    Layout.fillWidth: true
                    Layout.bottomMargin: 8
                    placeholder: "Search settings"
                    onEdited: {}
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentHeight: nav.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: nav
                        width: parent.width
                        spacing: 1
                        Repeater {
                            model: Schema.pages
                            delegate: ListRow {
                                required property var modelData
                                Layout.fillWidth: true
                                icon: modelData.icon
                                title: modelData.label
                                selected: !win.searching && win.page.id === modelData.id
                                onClicked: {
                                    search.clear();
                                    Settings.page = modelData.id;
                                    body.contentY = 0;
                                }
                            }
                        }
                    }
                }
            }
        }

        // ------------------------------------------------------------ page
        Flickable {
            id: body
            anchors.left: side.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            contentHeight: content.implicitHeight + 48
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: content
                x: Math.max(32, Math.round((body.width - width) / 2))
                y: 24
                width: win.twoColumns ? Math.min(body.width - 64, 1760) : Math.min(body.width - 64, 860)
                spacing: 22

                Text {
                    text: win.searching ? `Results for “${search.text.trim()}”` : win.page.label
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize + 9
                    font.weight: Font.DemiBold
                }

                // problems writing settings.lua / errors in it
                Rectangle {
                    Layout.fillWidth: true
                    visible: errText.text !== ""
                    implicitHeight: errText.implicitHeight + 20
                    radius: Theme.radiusMd
                    color: Qt.alpha(Theme.error, 0.12)
                    border.width: 1
                    border.color: Qt.alpha(Theme.error, 0.5)
                    Text {
                        id: errText
                        x: 12
                        y: 10
                        width: parent.width - 24
                        wrapMode: Text.Wrap
                        text: Settings.error || (Config.error && Config.error.stage === "settings" ? `settings.lua: ${Config.error.message}` : "")
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                    }
                }

                // search results: each with where it lives
                Repeater {
                    model: win.searching ? win.results : []
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: `${modelData.page} › ${modelData.section}`
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeTiny + 1
                        }
                        Card {
                            Layout.fillWidth: true
                            FieldRow {
                                Layout.fillWidth: true
                                field: modelData
                            }
                        }
                    }
                }
                Text {
                    visible: win.searching && win.results.length === 0
                    text: "Nothing matches"
                    color: Theme.textFaint
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize
                }

                // the page's sections: one column, or two side by side when the
                // window is wide (split where the fields balance)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 22
                    visible: !win.searching
                    Repeater {
                        model: win.sectionColumns
                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                            spacing: 22
                            Repeater {
                                model: modelData
                                delegate: SectionBox {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    section: modelData
                                }
                            }
                        }
                    }
                }

                // about
                Loader {
                    Layout.fillWidth: true
                    active: !win.searching && win.page.id === "about"
                    visible: active
                    sourceComponent: About {}
                }
            }
        }
    }

    component SectionBox: ColumnLayout {
        id: sec
        property var section: ({ title: "", fields: [] })
        spacing: 8
        Text {
            Layout.leftMargin: 4
            text: sec.section.title.toUpperCase()
            color: Theme.textMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny + 1
            font.weight: Font.DemiBold
            font.letterSpacing: 1
        }
        Card {
            Layout.fillWidth: true
            Repeater {
                model: sec.section.fields.filter(f => Schema.visible(f.when, p => Settings.value(p)))
                delegate: ColumnLayout {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    spacing: 0
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.leftMargin: 16
                        implicitHeight: 1
                        visible: index > 0
                        color: Theme.line
                    }
                    FieldRow {
                        Layout.fillWidth: true
                        field: modelData
                    }
                }
            }
        }
    }

    component Card: Rectangle {
        default property alias rows: col.data
        implicitHeight: col.implicitHeight + 8
        radius: Theme.radiusMd
        color: Theme.card
        border.width: 1
        border.color: Theme.frame
        ColumnLayout {
            id: col
            y: 4
            width: parent.width
            spacing: 0
        }
    }

    component About: ColumnLayout {
        spacing: 14
        Text {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Changes here are written to settings.lua straight away (only the value you change; your comments stay). Logic, custom widgets and hooks live in init.lua — anything init.lua sets shows up here as locked."
            color: Theme.textDim
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSize
        }
        Repeater {
            model: [
                { label: "Settings", path: Settings.file },
                { label: "Logic (init.lua)", path: Settings.initFile }
            ]
            delegate: RowLayout {
                required property var modelData
                spacing: 10
                Text {
                    Layout.preferredWidth: 130
                    text: modelData.label
                    color: Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeSmall
                }
                Text {
                    Layout.fillWidth: true
                    text: modelData.path
                    elide: Text.ElideMiddle
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                }
                Chip {
                    icon: "open_in_new"
                    text: "Open"
                    onClicked: Quickshell.execDetached(["xdg-open", modelData.path])
                }
            }
        }
        RowLayout {
            spacing: 8
            Chip {
                icon: "refresh"
                text: "Reload config"
                onClicked: Config.reload()
            }
        }
        Text {
            visible: Config.locked.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Set by init.lua: " + Config.locked.join(", ")
            color: Theme.warning
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeSmall
        }
    }
}
