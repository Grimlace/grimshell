import QtQuick
import QtQuick.Layouts
import qs.theme

// A list row: leading icon, title (+ optional subtitle), trailing items.
// `selected` marks the current choice (accent icon). Put extra controls in
// `trailing` (default content goes there too).
Item {
    id: root

    property string icon
    property bool iconFilled: false
    property string title
    property string subtitle
    property string meta // small mono text at the end (e.g. "53%")
    property bool selected: false
    property bool interactive: true
    default property alias trailing: trail.data
    property alias leading: lead.data
    readonly property bool hovered: mouse.containsMouse

    signal clicked(string button)

    Layout.fillWidth: true
    implicitHeight: Math.max(32, col.implicitHeight + 10)

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm + 1
        color: mouse.pressed ? Theme.pressed : root.hovered && root.interactive ? Theme.hover : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: e => root.clicked(e.button === Qt.RightButton ? "right" : e.button === Qt.MiddleButton ? "middle" : "left")
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 10

        Item {
            id: lead
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
            visible: children.length > 0
        }
        MaterialIcon {
            visible: root.icon !== ""
            icon: root.icon
            size: 18
            filled: root.iconFilled || root.selected
            color: root.selected ? Theme.primary : Theme.ink
        }
        Column {
            id: col
            Layout.fillWidth: true
            spacing: 1
            Text {
                width: parent.width
                text: root.title
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize - 0.5
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: root.subtitle !== ""
                text: root.subtitle
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeTiny + 1
                elide: Text.ElideRight
            }
        }
        Row {
            id: trail
            spacing: 8
            visible: children.length > 0
        }
        Text {
            visible: root.meta !== ""
            text: root.meta
            color: Theme.textMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny + 1
        }
    }
}
