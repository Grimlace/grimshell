import QtQuick
import qs.services
import qs.theme
import qs.components

// A widget defined in init.lua with qs.widget(id, { render, on_click, on_scroll }).
BarButton {
    id: root

    required property var item
    required property var bar
    readonly property var rendered: Config.widgetData[item.id] ?? null
    readonly property var meta: Config.widgets[item.id] ?? {}
    readonly property color fg: Theme.resolve(rendered?.color ?? "text")

    readonly property bool shown: rendered !== null && rendered.visible !== false
    hoverEnabled: meta.clickable || meta.scrollable
    clickable: hoverEnabled
    tooltip: rendered?.tooltip ?? ""
    onClicked: button => {
        if (meta.clickable)
            Config.widgetInput(item.id, button);
    }
    scrollable: meta.scrollable === true
    onScrolled: dir => {
        if (meta.scrollable)
            Config.widgetInput(item.id, dir > 0 ? "scroll_up" : "scroll_down");
    }

    Row {
        spacing: 5

        MaterialIcon {
            visible: !!root.rendered?.icon
            anchors.verticalCenter: parent.verticalCenter
            icon: root.rendered?.icon ?? ""
            size: Theme.barIconSize
            color: root.fg
        }
        Text {
            visible: text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.rendered?.text ?? ""
            color: root.fg
            font.family: Theme.fontUi
            font.pixelSize: Theme.barFontSize
        }
    }
}
