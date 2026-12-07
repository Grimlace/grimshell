import QtQuick
import QtQuick.Layouts
import qs.services
import qs.theme

// Collapsible titled frame (Genera-style header: mono, uppercase, dim).
// The summary shows in the header while collapsed. `headerExtra` holds
// controls placed before the chevron (e.g. a Toggle). `fixed`: always open,
// no chevron, the summary always shows. `columns`: its rows side by side.
Item {
    id: root

    property string title
    property string summary
    property bool collapsed: false
    property bool nested: false
    property bool fixed: false
    property int columns: 1
    // open, or still closing (its box keeps its size until the body is gone)
    readonly property bool expanded: clipper.height > 0.5
    // use instead of `visible` so Loaders/layouts collapse the space too
    property bool shown: true
    default property alias content: body.data
    property alias headerExtra: extra.data

    signal toggleRequested

    visible: shown
    implicitHeight: shown ? header.height + clipper.height : 0
    Layout.fillWidth: true

    Rectangle {
        anchors.fill: parent
        radius: root.nested ? Theme.radiusSm + 2 : Theme.radiusMd
        color: root.nested ? "transparent" : Theme.section
        border.width: root.nested ? 0 : 1
        border.color: Theme.sectionBorder
    }

    Item {
        id: header
        width: parent.width
        // control_center.header_height / subheader_height
        height: root.nested ? (Config.data.control_center?.subheader_height ?? 34) : (Config.data.control_center?.header_height ?? 46)

        Rectangle {
            anchors.fill: parent
            radius: root.nested ? Theme.radiusSm + 2 : Theme.radiusMd
            color: headerMouse.containsMouse ? Theme.hover : "transparent"
            Behavior on color {
                ColorAnimation {
                    duration: Theme.durFast
                }
            }
        }

        MouseArea {
            id: headerMouse
            anchors.fill: parent
            hoverEnabled: !root.fixed
            enabled: !root.fixed
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleRequested()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.nested ? 8 : 12
            anchors.rightMargin: root.nested ? 4 : 8
            spacing: 8

            Text {
                text: root.title.toUpperCase()
                color: root.nested ? Theme.textMuted : Theme.primary
                font.family: Theme.fontMono
                font.pixelSize: root.nested ? 10 : 11
                font.weight: Font.Bold
                font.letterSpacing: 0.9
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: root.summary
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
                elide: Text.ElideRight
                opacity: root.collapsed || root.fixed ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durNormal
                    }
                }
            }
            Row {
                id: extra
                spacing: 8
            }
            MaterialIcon {
                visible: !root.fixed
                icon: "expand_more"
                size: root.nested ? 16 : 18
                color: Theme.textFaint
                rotation: root.collapsed ? -90 : 0
                Behavior on rotation {
                    NumberAnimation {
                        duration: Theme.durSlow
                        easing.type: Theme.springEasing
                        easing.overshoot: Theme.springOvershoot
                    }
                }
            }
        }
    }

    Item {
        id: clipper
        anchors.top: header.bottom
        width: parent.width
        height: root.collapsed && !root.fixed ? 0 : body.implicitHeight + (root.nested ? 4 : 8)
        clip: true
        opacity: root.collapsed && !root.fixed ? 0 : 1
        Behavior on height {
            NumberAnimation {
                duration: Theme.durSlow
                easing.type: Theme.easing
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
            }
        }

        GridLayout {
            id: body
            x: root.nested ? 0 : 6
            width: parent.width - x * 2
            columns: root.columns
            columnSpacing: 6
            rowSpacing: 0
        }
    }
}
