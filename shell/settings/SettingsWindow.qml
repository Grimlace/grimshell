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
                x: 32
                y: 24
                width: Math.min(body.width - 64, 820)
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

                // the page's sections
                Repeater {
                    model: win.searching ? [] : win.page.sections.filter(s => Schema.visible(s.when, p => Settings.value(p)))
                    delegate: ColumnLayout {
                        id: sec
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            Layout.leftMargin: 4
                            text: sec.modelData.title.toUpperCase()
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeTiny + 1
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1
                        }
                        Card {
                            Layout.fillWidth: true
                            Repeater {
                                model: sec.modelData.fields.filter(f => Schema.visible(f.when, p => Settings.value(p)))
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
