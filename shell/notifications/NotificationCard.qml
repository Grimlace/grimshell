import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.theme
import qs.components

// One notification: icon/image · app · time · summary · body · actions.
// Left click: default action · middle/right click or ×: dismiss.
// `popup` cards are glass toasts with a timeout line; center cards are flat.
Item {
    id: card

    required property var entry
    property bool popup: false
    property real progress: 0 // popup timeout, 0..1
    property bool expanded: false
    readonly property bool hovered: hover.hovered
    readonly property bool critical: entry.urgency === "critical"
    readonly property var buttons: entry.actions.filter(a => a.id !== "default" && a.text !== "")
    // "-i symbol:<name>" (notify-send): a Material Symbol in theme colours
    // instead of an icon-theme image, e.g. symbol:battery_alert
    // (libnotify may pass -i as the image instead of the app icon: check both)
    readonly property string symbol: {
        const m = /symbol:([A-Za-z0-9_]+)/.exec(`${entry.appIcon ?? ""} ${entry.image ?? ""}`);
        return m ? m[1] : "";
    }
    // the image, unless it is just the symbol name echoed back by the sender
    readonly property string image: symbol ? "" : (entry.image ?? "")
    readonly property string iconSource: {
        const i = entry.appIcon;
        if (!i || symbol)
            return "";
        if (i.startsWith("/") || i.startsWith("file:") || i.startsWith("image:"))
            return i.startsWith("/") ? "file://" + i : i;
        return Quickshell.iconPath(DesktopEntries.heuristicLookup(i)?.icon || i, true);
    }

    implicitHeight: body.implicitHeight + 24

    HoverHandler {
        id: hover
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusMd
        color: card.popup ? Theme.popup : hover.hovered ? Theme.hover : Theme.card
        border.width: 1
        border.color: card.critical ? Qt.alpha(Theme.error, 0.55) : card.popup ? Theme.popupBorder : Theme.frame
        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }
    // timeout line
    Rectangle {
        visible: card.popup && card.progress > 0
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.leftMargin: Theme.radiusMd
        height: 2
        radius: 1
        width: (parent.width - Theme.radiusMd * 2) * (1 - card.progress)
        color: Qt.alpha(card.critical ? Theme.error : Theme.primary, 0.6)
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => {
            if (e.button === Qt.LeftButton) {
                // long bodies expand first (in the center), then act
                if (!card.popup && bodyText.truncated && !card.expanded)
                    card.expanded = true;
                else
                    Notifs.activate(card.entry);
            } else {
                Notifs.remove(card.entry);
            }
        }
    }

    RowLayout {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 12

        // icon: the notification's image, else the app icon
        Item {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 36
            implicitHeight: 36
            ClippingRectangle {
                anchors.fill: parent
                radius: 10
                color: Theme.surface
                visible: card.image !== ""
                Image {
                    anchors.fill: parent
                    source: card.image
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(72, 72)
                    asynchronous: true
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: 10
                visible: card.image === ""
                color: card.critical ? Qt.alpha(Theme.error, 0.16) : card.symbol ? Theme.accentSoft : Theme.surface
                ThemedIcon {
                    anchors.centerIn: parent
                    implicitSize: 22
                    visible: card.iconSource !== "" && status === Image.Ready
                    source: card.iconSource
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    visible: card.iconSource === ""
                    icon: card.symbol || (card.critical ? "priority_high" : "notifications")
                    size: card.symbol ? 22 : 20
                    filled: card.symbol !== ""
                    color: card.critical ? Theme.error : card.symbol ? Theme.primary : Theme.ink
                }
            }
            // small app badge over an image
            ThemedIcon {
                visible: card.image !== "" && card.iconSource !== ""
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: -3
                implicitSize: 16
                source: card.iconSource
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    text: card.entry.summary || card.entry.app
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize
                    font.weight: Font.DemiBold
                }
                Text {
                    text: [card.popup && card.entry.summary ? card.entry.app : "", Notifs.ago(card.entry.time, Notifs.now)].filter(s => s).join(" · ")
                    color: Theme.textFaint
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    visible: !(card.popup && closeBtn.visible)
                }
                IconButton {
                    id: closeBtn
                    visible: card.hovered
                    framed: false
                    size: 20
                    iconSize: 14
                    icon: "close"
                    onClicked: Notifs.remove(card.entry)
                }
            }
            Text {
                id: bodyText
                Layout.fillWidth: true
                visible: text !== ""
                text: card.entry.body
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: card.expanded ? 40 : card.popup ? 3 : 4
                elide: Text.ElideRight
                color: Theme.textDim
                linkColor: Theme.primary
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize - 1
                onLinkActivated: url => Qt.openUrlExternally(url)
            }

            // actions
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 6
                visible: card.buttons.length > 0
                spacing: 6
                Repeater {
                    model: card.buttons
                    delegate: QuickTile {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 28
                        label: modelData.text
                        onClicked: Notifs.invoke(card.entry, modelData.id)
                    }
                }
            }
        }
    }
}
