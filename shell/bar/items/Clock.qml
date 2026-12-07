import QtQuick
import Quickshell
import qs.services
import qs.theme
import qs.components
import "../../lib/strftime.js" as Strftime

// Options: format, tooltip_format, locale, font ("ui" | "mono" | "clock" | family).
// Click opens the dashboard (calendar · clock · media · wallpapers).
BarButton {
    id: root

    required property var item
    required property var bar
    readonly property string fmt: item.format ?? Config.clock.format
    readonly property string localeName: item.locale ?? Config.clock.locale ?? ""

    padX: 10
    tooltip: Strftime.format(item.tooltip_format ?? Config.clock.tooltip_format, clock.date, localeName)
    onClicked: Shell.toggle("dashboard", root.bar?.screen)

    Text {
        text: Strftime.format(root.fmt, clock.date, root.localeName)
        color: Theme.barText
        font.family: Theme.font(root.item.font ?? Config.clock.font ?? "clock")
        font.pixelSize: Theme.barFontSize - 0.5
        font.weight: Font.Medium
        font.features: ({ "tnum": 1 })
    }

    SystemClock {
        id: clock
        precision: Strftime.needsSeconds(root.fmt) ? SystemClock.Seconds : SystemClock.Minutes
    }
}
