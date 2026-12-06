import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.theme
import qs.components

// Wallpapers tab: every image in the wallpaper folder as a thumbnail.
// Left click: set everywhere · right click: this monitor only.
// The folder itself isn't shown; "Change" opens a folder dialog.
Item {
    id: page

    property string screenName
    // which monitor a click sets: "" = all of them (shown with 2+ monitors)
    property string target: ""
    readonly property var screens: Quickshell.screens.map(s => s.name)
    readonly property string selected: target ? Wallpaper.pathFor(target) : Wallpaper.current
    function apply(path: string) {
        if (target)
            Wallpaper.setFor(target, path);
        else
            Wallpaper.set(path);
    }
    // thumbnails only once the dashboard has been opened (not at boot)
    property bool seen: false
    Component.onCompleted: seen = Shell.open === "dashboard"
    Connections {
        target: Shell
        function onOpenChanged() {
            if (Shell.open === "dashboard")
                page.seen = true;
        }
    }

    function change() {
        Shell.close(); // the dialog is a normal window; get out of its way
        Wallpaper.changeFolder();
    }

    // ---- empty: no folder / no images
    ColumnLayout {
        anchors.centerIn: parent
        visible: Wallpaper.images.length === 0 && !Wallpaper.loading
        spacing: 4

        MaterialIcon {
            Layout.alignment: Qt.AlignHCenter
            icon: "wallpaper"
            size: 40
            color: Theme.textFaint
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 8
            text: Wallpaper.folderExists ? "No images in this folder" : "No wallpaper folder yet"
            color: Theme.text
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSize
            font.weight: Font.DemiBold
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 14
            text: "Pick a folder; every image in it shows up here."
            color: Theme.textMuted
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSizeSmall
        }
        QuickTile {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 150
            implicitHeight: 34
            icon: "folder_open"
            label: "Choose folder…"
            on: true
            onClicked: page.change()
        }
    }

    // ---- toolbar + grid
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        anchors.bottomMargin: 0
        visible: Wallpaper.images.length > 0
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: `${Wallpaper.images.length} image${Wallpaper.images.length === 1 ? "" : "s"}`
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall
            }
            Segmented {
                visible: page.screens.length > 1
                implicitWidth: 96 + page.screens.length * 76
                implicitHeight: 28
                options: [{ key: "", label: "All monitors" }].concat(page.screens.map(n => ({ key: n, label: n })))
                current: page.target
                onPicked: k => page.target = k
            }
            QuickTile {
                visible: page.target !== "" && Wallpaper.outputs[page.target] !== undefined
                implicitWidth: 120
                implicitHeight: 28
                icon: "link"
                label: "Use shared"
                tooltip: "Show the same wallpaper as the other monitors"
                onClicked: Wallpaper.clearFor(page.target)
            }
            Item {
                Layout.fillWidth: true
            }
            Segmented {
                implicitWidth: 180
                implicitHeight: 28
                options: [
                    { key: "fill", label: "Fill" },
                    { key: "fit", label: "Fit" },
                    { key: "center", label: "Center" }
                ]
                current: Wallpaper.fit
                onPicked: k => Wallpaper.setFit(k)
            }
            QuickTile {
                implicitWidth: 92
                implicitHeight: 28
                icon: "edit"
                label: "Change"
                tooltip: "Choose another folder"
                onClicked: page.change()
            }
        }

        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: page.seen ? Wallpaper.images : []
            readonly property int columns: 4
            cellWidth: width / columns
            cellHeight: cellWidth * 10 / 16 + 26
            boundsBehavior: Flickable.StopAtBounds
            bottomMargin: 14

            delegate: Item {
                id: th
                required property string modelData
                readonly property bool current: page.selected === modelData
                readonly property string name: modelData.split("/").pop()
                width: grid.cellWidth
                height: grid.cellHeight

                Item {
                    id: frame
                    x: 5
                    y: 5
                    width: parent.width - 10
                    height: width * 10 / 16
                    scale: mouse.containsMouse ? 1.03 : 1
                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.durNormal
                            easing.type: Theme.springEasing
                            easing.overshoot: Theme.springOvershoot
                        }
                    }

                    // selection ring
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -2.5
                        radius: 12
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.primary
                        opacity: th.current ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.durNormal
                            }
                        }
                    }
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: 10
                        color: Theme.surface
                        Image {
                            anchors.fill: parent
                            // cached 320×200 copy (made once by the daemon)
                            source: ImageCache.url(th.modelData, 320, 200, false)
                            sourceSize: Qt.size(320, 200)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durNormal
                                }
                            }
                        }
                    }
                }
                Text {
                    anchors.top: frame.bottom
                    anchors.topMargin: 5
                    x: frame.x
                    width: frame.width
                    text: th.name
                    elide: Text.ElideMiddle
                    color: th.current ? Theme.text : Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny + 0.5
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: e => {
                        if (e.button === Qt.RightButton)
                            Wallpaper.setFor(page.screenName, th.modelData);
                        else
                            page.apply(th.modelData);
                    }
                }
                Tooltip {
                    target: th
                    text: page.target ? `Left: set on ${page.target} · Right: this monitor only` : "Left: set everywhere · Right: this monitor only"
                    show: mouse.containsMouse
                }
            }
        }
    }
}
