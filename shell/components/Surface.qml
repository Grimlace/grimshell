import QtQuick
import QtQuick.Effects
import qs.theme

// The panel/popup card: themed fill, hairline border, soft shadow.
// Leave `shadowMargin` free around it inside the window so the shadow fits.
Item {
    id: root

    default property alias content: body.data
    property real radius: Theme.radiusLg
    property color color: Theme.popup
    property color borderColor: Theme.popupBorder
    property bool shadow: true
    readonly property real shadowMargin: 24

    RectangularShadow {
        visible: root.shadow
        anchors.fill: body
        radius: root.radius
        offset.y: 10
        blur: 28
        spread: -6
        color: Theme.shadowColor
    }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: root.radius
        color: root.color
        border.width: 1
        border.color: root.borderColor
        clip: true
    }
}
