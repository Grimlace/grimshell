"""A fake MPRIS player for the headless harness: `player <name>` in a scenario.

Owns org.mpris.MediaPlayer2.<name> on the harness's private session bus and
answers like a playing music app (title, artist, length, volume, controls).
"""

import asyncio
import sys

from dbus_next import Variant
from dbus_next.aio import MessageBus
from dbus_next.service import PropertyAccess, ServiceInterface, dbus_property, method

NAME = sys.argv[1] if len(sys.argv) > 1 else "Spotify"
LENGTH = 214_000_000  # µs


class Root(ServiceInterface):
    def __init__(self):
        super().__init__("org.mpris.MediaPlayer2")

    @method()
    def Raise(self):
        pass

    @method()
    def Quit(self):
        pass

    @dbus_property(access=PropertyAccess.READ)
    def CanQuit(self) -> "b":
        return False

    @dbus_property(access=PropertyAccess.READ)
    def CanRaise(self) -> "b":
        return True

    @dbus_property(access=PropertyAccess.READ)
    def HasTrackList(self) -> "b":
        return False

    @dbus_property(access=PropertyAccess.READ)
    def Identity(self) -> "s":
        return NAME

    @dbus_property(access=PropertyAccess.READ)
    def DesktopEntry(self) -> "s":
        return NAME.lower()

    @dbus_property(access=PropertyAccess.READ)
    def SupportedUriSchemes(self) -> "as":
        return []

    @dbus_property(access=PropertyAccess.READ)
    def SupportedMimeTypes(self) -> "as":
        return []


class Player(ServiceInterface):
    def __init__(self):
        super().__init__("org.mpris.MediaPlayer2.Player")
        self.status = "Playing"
        self.volume = 0.7

    @method()
    def PlayPause(self):
        self.status = "Paused" if self.status == "Playing" else "Playing"
        self.emit_properties_changed({"PlaybackStatus": self.status})

    @method()
    def Play(self):
        self.status = "Playing"
        self.emit_properties_changed({"PlaybackStatus": self.status})

    @method()
    def Pause(self):
        self.status = "Paused"
        self.emit_properties_changed({"PlaybackStatus": self.status})

    @method()
    def Stop(self):
        self.Pause()

    @method()
    def Next(self):
        pass

    @method()
    def Previous(self):
        pass

    @method()
    def Seek(self, offset: "x"):
        pass

    @method()
    def SetPosition(self, track: "o", pos: "x"):
        pass

    @dbus_property(access=PropertyAccess.READ)
    def PlaybackStatus(self) -> "s":
        return self.status

    @dbus_property(access=PropertyAccess.READ)
    def Metadata(self) -> "a{sv}":
        return {
            "mpris:trackid": Variant("o", "/org/mpris/MediaPlayer2/track/1"),
            "mpris:length": Variant("x", LENGTH),
            "xesam:title": Variant("s", "Merry-Go-Round of Life"),
            "xesam:artist": Variant("as", ["Joe Hisaishi"]),
            "xesam:album": Variant("s", "Howl's Moving Castle"),
        }

    @dbus_property(access=PropertyAccess.READ)
    def Position(self) -> "x":
        return 61_000_000

    @dbus_property()
    def Volume(self) -> "d":
        return self.volume

    @Volume.setter
    def Volume(self, v: "d"):
        self.volume = v
        self.emit_properties_changed({"Volume": v})

    @dbus_property(access=PropertyAccess.READ)
    def Rate(self) -> "d":
        return 1.0

    @dbus_property(access=PropertyAccess.READ)
    def MinimumRate(self) -> "d":
        return 1.0

    @dbus_property(access=PropertyAccess.READ)
    def MaximumRate(self) -> "d":
        return 1.0

    @dbus_property(access=PropertyAccess.READ)
    def CanGoNext(self) -> "b":
        return True

    @dbus_property(access=PropertyAccess.READ)
    def CanGoPrevious(self) -> "b":
        return True

    @dbus_property(access=PropertyAccess.READ)
    def CanPlay(self) -> "b":
        return True

    @dbus_property(access=PropertyAccess.READ)
    def CanPause(self) -> "b":
        return True

    @dbus_property(access=PropertyAccess.READ)
    def CanSeek(self) -> "b":
        return True

    @dbus_property(access=PropertyAccess.READ)
    def CanControl(self) -> "b":
        return True


async def main():
    bus = await MessageBus().connect()
    bus.export("/org/mpris/MediaPlayer2", Root())
    bus.export("/org/mpris/MediaPlayer2", Player())
    await bus.request_name(f"org.mpris.MediaPlayer2.{NAME.lower()}")
    await asyncio.get_running_loop().create_future()


asyncio.run(main())
