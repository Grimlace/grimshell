import QtQuick
import qs.services
import qs.theme

// Shown while the Lua config has an error; the shell keeps the last good config.
Text {
    anchors.verticalCenter: parent?.verticalCenter
    visible: Config.error !== null
    text: Config.error ? `⚠ ${Config.error.stage}.lua` : ""
    color: Theme.error
    font.family: Theme.fontUi
    font.pixelSize: Theme.fontSize
    font.weight: Font.Bold
}
