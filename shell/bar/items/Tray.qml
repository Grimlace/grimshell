import QtQuick
import Quickshell.Services.SystemTray
import qs.services
import qs.theme
import qs.components

// StatusNotifier tray ("background apps").
Row {
    id: root

    required property var item
    required property var bar
    readonly property int iconSize: item.icon_size ?? Config.data.tray?.icon_size ?? Theme.barIconSize

    readonly property bool shown: SystemTray.items.values.length > 0
    spacing: 2

    Repeater {
        model: SystemTray.items

        delegate: BarButton {
            id: entry

            required property SystemTrayItem modelData
            padX: 5
            active: Shell.isOpen("traymenu", root.bar?.screen) && Shell.trayItem === modelData
            tooltip: modelData.tooltipTitle || modelData.title || modelData.id

            function openMenu() {
                if (!modelData.hasMenu)
                    return;
                if (Config.data.tray?.native_menu === true) {
                    const pos = entry.mapToItem(root.bar.contentItem, 0, entry.height + 4);
                    return modelData.display(root.bar, pos.x, pos.y);
                }
                // grimshell-styled menu (bar/TrayMenu.qml)
                const p = entry.mapToItem(null, 0, 0);
                if (Shell.isOpen("traymenu", root.bar?.screen) && Shell.trayItem === modelData)
                    return Shell.close();
                Shell.close(); // another item's menu may be open: reopen fresh
                Shell.trayItem = modelData;
                Shell.show("traymenu", root.bar?.screen, { x: p.x, w: entry.width, bottom: Config.bar.position === "bottom" });
            }

            onClicked: button => {
                if (button === "right" || (button === "left" && modelData.onlyMenu))
                    openMenu();
                else if (button === "middle")
                    modelData.secondaryActivate();
                else
                    modelData.activate();
            }
            scrollable: true
            onScrolled: dir => modelData.scroll(dir * 120, false)

            ThemedIcon {
                source: entry.modelData.icon
                tint: Theme.barInk
                implicitSize: root.iconSize
            }
        }
    }
}
