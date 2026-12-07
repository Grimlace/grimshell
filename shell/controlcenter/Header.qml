import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.theme
import qs.components

// your picture · user name · screenshot, settings, lock, power
RowLayout {
    id: root
    spacing: 6

    Layout.leftMargin: 16
    Layout.rightMargin: 16
    Layout.topMargin: 12
    Layout.bottomMargin: 12

    Rectangle {
        implicitWidth: 36
        implicitHeight: 36
        radius: 18
        color: Theme.surface
        border.width: 1
        border.color: Theme.frameStrong

        ClippingRectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: width / 2
            color: "transparent"
            visible: SystemInfo.avatar !== ""
            Image {
                anchors.fill: parent
                source: SystemInfo.avatar
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(72, 72)
            }
        }
        MaterialIcon {
            anchors.centerIn: parent
            visible: SystemInfo.avatar === ""
            icon: "person"
            filled: true
            size: 20
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        text: SystemInfo.user
        elide: Text.ElideRight
        color: Theme.text
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontSize + 2
        font.weight: Font.DemiBold
    }

    // niri's own screenshot tool, through its CLI (fills in the options each
    // niri version expects); after the panel has slid away so it isn't in it
    IconButton {
        icon: "screenshot_region"
        tooltip: "Screenshot (right: whole screen)"
        onClicked: b => {
            shot.whole = b === "right";
            Shell.close();
            shot.restart();
        }
    }
    Timer {
        id: shot
        property bool whole: false
        interval: Theme.durSlow * 1.2 + 120
        onTriggered: Quickshell.execDetached(["niri", "msg", "action", whole ? "screenshot-screen" : "screenshot"])
    }
    Rectangle {
        implicitWidth: 1
        implicitHeight: 18
        color: Theme.line
    }
    IconButton {
        icon: "settings"
        tooltip: "Settings"
        onClicked: {
            Shell.close();
            Settings.show("");
        }
    }
    IconButton {
        icon: "lock"
        tooltip: "Lock"
        onClicked: Lock.lock()
    }
    IconButton {
        icon: "power_settings_new"
        danger: true
        tooltip: "Power menu"
        onClicked: Shell.show("powermenu")
    }
}
