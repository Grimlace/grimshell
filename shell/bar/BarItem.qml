import QtQuick
import qs.services
import qs.bar.items

// Resolves a config item ({ id, ...options }) to its component:
// built-in id → that item, id registered with qs.widget() → LuaWidget,
// anything else → Placeholder.
Loader {
    id: root

    required property var modelData
    property var bar

    anchors.verticalCenter: parent?.verticalCenter
    readonly property var config: modelData

    // percentage anchor, if any (used by Bar's layout)
    readonly property real at: config.at ?? -1

    // Items hide themselves by setting `shown: false` (e.g. empty tray).
    visible: status === Loader.Ready && (item?.shown ?? true)

    sourceComponent: {
        if (Config.widgets[config.id] !== undefined)
            return luaWidget;
        switch (config.id) {
        case "workspaces":
            return workspaces;
        case "window_title":
            return windowTitle;
        case "clock":
            return clock;
        case "tray":
            return tray;
        case "status":
        case "audio":
        case "network":
        case "bluetooth":
        case "battery":
            return statusItem;
        case "power":
            return power;
        case "notifications":
            return notifications;
        case "launcher":
            return launcher;
        case "weather":
            return weather;
        case "clipboard":
            return clipboard;
        case "keyboard":
            return keyboard;
        case "privacy":
            return privacy;
        default:
            return placeholder;
        }
    }

    Component {
        id: workspaces
        Workspaces {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: windowTitle
        WindowTitle {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: clock
        Clock {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: tray
        Tray {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: statusItem
        Status {
            item: root.config
            bar: root.bar
            parts: root.config.id === "status" ? (root.config.parts ?? ["network", "bluetooth", "audio", "battery"]) : [root.config.id]
        }
    }
    Component {
        id: power
        Power {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: notifications
        Notifications {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: launcher
        Launcher {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: weather
        WeatherItem {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: clipboard
        ClipboardItem {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: keyboard
        KeyboardItem {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: privacy
        PrivacyItem {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: luaWidget
        LuaWidget {
            item: root.config
            bar: root.bar
        }
    }
    Component {
        id: placeholder
        Placeholder {
            item: root.config
            bar: root.bar
        }
    }
}
