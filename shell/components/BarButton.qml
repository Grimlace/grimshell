import QtQuick
import qs.services
import qs.theme

// Base for bar items: a pill that reacts to hover/press. With
// bar.items_style = "islands" every item gets its own capsule.
Item {
    id: root

    default property alias content: inner.data
    property real padX: 5
    property bool active: false
    property bool hoverEnabled: true
    property bool clickable: true
    // no capsule / hover fill of its own (a container of other buttons)
    property bool bare: false
    property string tooltip: ""
    // false: the wheel passes through to the bar (bar.scroll)
    property bool scrollable: false
    readonly property bool hovered: hover.hovered
    readonly property bool islands: Config.bar.items_style === "islands"

    signal clicked(string button)
    signal scrolled(int direction) // +1 up, -1 down

    implicitHeight: Math.max(inner.childrenRect.height + 6, Config.bar.item_height ?? 26)
    // never narrower than tall: icon-only items become square buttons
    implicitWidth: Math.max(inner.childrenRect.width + padX * 2, implicitHeight)

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        visible: !root.bare
        color: {
            if (root.islands)
                return (root.active || (root.hovered && root.hoverEnabled)) ? Theme.islandHover : Theme.island;
            if (root.active)
                return Qt.alpha(Theme.barText, 0.1);
            return root.hovered && root.hoverEnabled ? Theme.barHover : "transparent";
        }
        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }

    // Clicks sit below the content so child MouseAreas (e.g. per-dot) win.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: e => root.clicked(e.button === Qt.RightButton ? "right" : e.button === Qt.MiddleButton ? "middle" : "left")
        onWheel: w => {
            if (!root.scrollable) {
                w.accepted = false;
                return;
            }
            root.scrolled(w.angleDelta.y > 0 ? 1 : -1);
        }
    }

    HoverHandler {
        id: hover
    }

    Item {
        id: inner
        x: root.padX
        y: (root.height - childrenRect.height) / 2
        width: childrenRect.width
        height: childrenRect.height
    }

    Tooltip {
        target: root
        text: root.tooltip
        show: root.hovered
    }
}
