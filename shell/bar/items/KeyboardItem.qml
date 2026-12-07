import QtQuick
import qs.services
import qs.theme
import qs.components

// Keyboard layout (from niri). Click: next layout · right click: previous.
// Options: labels = { ["Spanish (Latin American)"] = "LA" }, show_icon.
// Hidden with a single layout.
BarButton {
    id: root

    required property var item
    required property var bar

    readonly property bool shown: Niri.layouts.length > 1 || root.item.always === true
    // "English (US)" -> "US", "Spanish (Latin American)" -> "LA", "German" -> "DE";
    // or your own: labels = { ["English (US)"] = "EN" }
    readonly property var codes: ({ english: "EN", spanish: "ES", portuguese: "PT", french: "FR", german: "DE", italian: "IT", russian: "RU", ukrainian: "UA", polish: "PL", dutch: "NL", swedish: "SE", norwegian: "NO", danish: "DK", finnish: "FI", czech: "CZ", turkish: "TR", greek: "GR", japanese: "JA", korean: "KO", chinese: "ZH", arabic: "AR", hebrew: "HE" })
    function short(name: string): string {
        const own = (root.item.labels ?? {})[name];
        if (own)
            return own;
        const m = name.match(/\(([^)]+)\)/);
        if (m) {
            const words = m[1].trim().split(/[\s,]+/);
            if (words.length > 1)
                return words.map(w => w[0]).join("").slice(0, 3).toUpperCase();
            if (words[0].length <= 3)
                return words[0].toUpperCase();
        }
        return codes[name.split(/[\s(]/)[0].toLowerCase()] ?? name.slice(0, 2).toUpperCase();
    }

    padX: 8
    scrollable: true
    tooltip: Niri.layout
    onClicked: button => Niri.switchLayout(button !== "right")
    onScrolled: dir => Niri.switchLayout(dir < 0)

    Row {
        spacing: 5
        MaterialIcon {
            visible: root.item.show_icon !== false
            anchors.verticalCenter: parent.verticalCenter
            icon: "keyboard"
            size: Theme.barIconSize
            color: Theme.barInk
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.short(Niri.layout)
            color: Theme.barText
            font.family: Theme.fontMono
            font.pixelSize: Theme.barFontSize - 1.5
            font.weight: Font.DemiBold
        }
    }
}
