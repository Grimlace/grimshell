import QtQuick
import Quickshell
import qs.theme

// Icon for a window's app_id (niri) via its .desktop entry, with a fallback.
ThemedIcon {
    property string appId: ""
    property real size: Theme.iconSize

    implicitSize: size
    source: {
        const entry = appId ? DesktopEntries.heuristicLookup(appId) : null;
        return Quickshell.iconPath(entry?.icon || appId, "application-x-executable");
    }
}
