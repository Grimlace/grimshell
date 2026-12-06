import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.theme
import qs.components

// avatar · user @ host · "niri · up 1d 2h · 96% charging" · action buttons
RowLayout {
    id: root
    spacing: 12

    Layout.leftMargin: 16
    Layout.rightMargin: 16
    Layout.topMargin: 14
    Layout.bottomMargin: 10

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

    Column {
        Layout.fillWidth: true
        spacing: 2
        Text {
            textFormat: Text.StyledText
            text: `${SystemInfo.user} <font color="${Theme.textMuted}">@ ${SystemInfo.host}</font>`
            color: Theme.text
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSize + 1
            font.weight: Font.DemiBold
        }
        Text {
            text: ["niri", `up ${SystemInfo.uptimeText}`, Battery.present ? Battery.summary : ""].filter(s => s).join(" · ")
            color: Theme.textMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny + 1
        }
    }

    IconButton {
        icon: "screenshot_region"
        tooltip: "Screenshot (right: whole screen)"
        onClicked: b => {
            Shell.close();
            Niri.action(b === "right" ? { ScreenshotScreen: {} } : { Screenshot: {} });
        }
    }
    IconButton {
        icon: Theme.dark ? "light_mode" : "dark_mode"
        tooltip: Theme.dark ? "Light mode" : "Dark mode"
        onClicked: Theme.toggleMode()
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
