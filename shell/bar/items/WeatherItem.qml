import QtQuick
import qs.services
import qs.theme
import qs.components

// Weather: icon + temperature. Click: the dashboard's calendar (forecast) ·
// right click: refresh. Options: show_text (the condition, e.g. "Rain").
BarButton {
    id: root

    required property var item
    required property var bar

    readonly property bool shown: Weather.enabled
    Component.onCompleted: Weather.users++
    Component.onDestruction: Weather.users--

    padX: 9
    tooltip: Weather.ready ? `${Weather.place ? Weather.place + " · " : ""}${Weather.text} · feels ${Weather.deg(Weather.feels)}\nH ${Weather.deg(Weather.high)}  L ${Weather.deg(Weather.low)} · ${Weather.humidity}% · ${Math.round(Weather.wind)} ${Weather.windUnit}` : (Weather.error || "Loading weather…")
    onClicked: button => {
        if (button === "right")
            return Weather.refresh();
        Shell.dashboardTab = "calendar";
        Shell.toggle("dashboard", root.bar?.screen);
    }

    Row {
        spacing: 5
        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            icon: Weather.ready ? Weather.icon : Weather.error ? "cloud_off" : "cloud"
            size: Theme.barIconSize
            color: Theme.barInk
        }
        Text {
            visible: Weather.ready
            anchors.verticalCenter: parent.verticalCenter
            text: Weather.deg(Weather.temp) + (root.item.show_text ? "  " + Weather.text : "")
            color: Theme.barText
            font.family: Theme.fontUi
            font.pixelSize: Theme.barFontSize - 0.5
            font.weight: Font.Medium
            font.features: ({ "tnum": 1 })
        }
    }
}
