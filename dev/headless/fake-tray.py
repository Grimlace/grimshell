"""A fake tray app for the headless harness: `trayapp` in a scenario.

Registers a StatusNotifierItem with a dbusmenu (plain items, a checkbox, radio
items, a disabled item, separators and a submenu) on the harness's private
session bus. Clicked items are printed to stderr.
"""

import asyncio
import os
import sys

from dbus_next import Variant
from dbus_next.aio import MessageBus
from dbus_next.service import PropertyAccess, ServiceInterface, dbus_property, method, signal

# id -> (props, children)
MENU = {
    0: ({"children-display": Variant("s", "submenu")}, [1, 2, 3, 4, 5, 6, 7, 8, 9]),
    1: ({"label": Variant("s", "_Open Window"), "icon-name": Variant("s", "window-new")}, []),
    2: ({"label": Variant("s", "Start minimized"), "toggle-type": Variant("s", "checkmark"), "toggle-state": Variant("i", 1)}, []),
    3: ({"type": Variant("s", "separator")}, []),
    4: ({"label": Variant("s", "Online"), "toggle-type": Variant("s", "radio"), "toggle-state": Variant("i", 1)}, []),
    5: ({"label": Variant("s", "Away"), "toggle-type": Variant("s", "radio"), "toggle-state": Variant("i", 0)}, []),
    6: ({"label": Variant("s", "Settings"), "children-display": Variant("s", "submenu")}, [10, 11]),
    7: ({"label": Variant("s", "Check for updates"), "enabled": Variant("b", False)}, []),
    8: ({"type": Variant("s", "separator")}, []),
    9: ({"label": Variant("s", "Quit"), "icon-name": Variant("s", "application-exit")}, []),
    10: ({"label": Variant("s", "Preferences…")}, []),
    11: ({"label": Variant("s", "About")}, []),
}


def layout(i, depth):
    props, kids = MENU[i]
    children = [Variant("(ia{sv}av)", layout(k, depth - 1)) for k in kids] if depth != 0 else []
    return [i, props, children]


class DBusMenu(ServiceInterface):
    def __init__(self):
        super().__init__("com.canonical.dbusmenu")

    @method()
    def GetLayout(self, parent: "i", depth: "i", names: "as") -> "u(ia{sv}av)":
        print(f"[fake-tray] GetLayout {parent} {depth}", file=sys.stderr, flush=True)
        return [1, layout(parent, depth)]

    @method()
    def GetGroupProperties(self, ids: "ai", names: "as") -> "a(ia{sv})":
        return [[i, MENU[i][0]] for i in (ids or MENU.keys()) if i in MENU]

    @method()
    def GetProperty(self, id: "i", name: "s") -> "v":
        return MENU[id][0].get(name, Variant("s", ""))

    @method()
    def Event(self, id: "i", event: "s", data: "v", timestamp: "u"):
        if event == "clicked":
            print(f"[fake-tray] clicked {id} {MENU[id][0].get('label', Variant('s', '')).value}", file=sys.stderr, flush=True)

    @method()
    def EventGroup(self, events: "a(isvu)") -> "ai":
        for id, event, data, ts in events:
            self.Event(id, event, data, ts)
        return []

    @method()
    def AboutToShow(self, id: "i") -> "b":
        print(f"[fake-tray] AboutToShow {id}", file=sys.stderr, flush=True)
        return False

    @method()
    def AboutToShowGroup(self, ids: "ai") -> "aiai":
        return [[], []]

    @signal()
    def LayoutUpdated(self) -> "ui":
        return [1, 0]

    @dbus_property(access=PropertyAccess.READ)
    def Version(self) -> "u":
        return 3

    @dbus_property(access=PropertyAccess.READ)
    def TextDirection(self) -> "s":
        return "ltr"

    @dbus_property(access=PropertyAccess.READ)
    def Status(self) -> "s":
        return "normal"

    @dbus_property(access=PropertyAccess.READ)
    def IconThemePath(self) -> "as":
        return []


class Item(ServiceInterface):
    def __init__(self):
        super().__init__("org.kde.StatusNotifierItem")

    @dbus_property(access=PropertyAccess.READ)
    def Category(self) -> "s":
        return "ApplicationStatus"

    @dbus_property(access=PropertyAccess.READ)
    def Id(self) -> "s":
        return "fake-tray"

    @dbus_property(access=PropertyAccess.READ)
    def Title(self) -> "s":
        return "Fake Tray App"

    @dbus_property(access=PropertyAccess.READ)
    def Status(self) -> "s":
        return "Active"

    @dbus_property(access=PropertyAccess.READ)
    def IconName(self) -> "s":
        return "firefox"

    @dbus_property(access=PropertyAccess.READ)
    def ItemIsMenu(self) -> "b":
        return False

    @dbus_property(access=PropertyAccess.READ)
    def Menu(self) -> "o":
        return "/MenuBar"

    @method()
    def Activate(self, x: "i", y: "i"):
        print("[fake-tray] activate", file=sys.stderr, flush=True)

    @method()
    def SecondaryActivate(self, x: "i", y: "i"):
        pass

    @method()
    def ContextMenu(self, x: "i", y: "i"):
        pass

    @method()
    def Scroll(self, delta: "i", orientation: "s"):
        pass


async def main():
    bus = await MessageBus().connect()
    bus.export("/StatusNotifierItem", Item())
    bus.export("/MenuBar", DBusMenu())
    name = f"org.kde.StatusNotifierItem-{os.getpid()}-1"
    await bus.request_name(name)
    for _ in range(20):
        try:
            intro = await bus.introspect("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher")
            watcher = bus.get_proxy_object("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", intro)
            await watcher.get_interface("org.kde.StatusNotifierWatcher").call_register_status_notifier_item(name)
            break
        except Exception:
            await asyncio.sleep(0.5)
    await asyncio.Future()


asyncio.run(main())
