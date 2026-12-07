import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components

// Dashboard: opens from the clock, centred under the bar. A tab line
// (Calendar · Clock · Media · Wallpapers) over sliding pages.
// ←/→ switch tab (when nothing else wants the keys), Esc closes.
// Lua: dashboard = { tabs = { … }, width = 860, height = 580 }
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var cfg: Config.data.dashboard ?? ({})
    readonly property bool wanted: Shell.isOpen("dashboard", modelData)
    readonly property real gap: Config.bar.margin + 8

    // pages that exist so far, in the configured order
    readonly property var pages: ({
            calendar: { label: "Calendar", component: calendarPage },
            clock: { label: "Clock", component: clockPage },
            media: { label: "Media", component: mediaPage },
            wallpapers: { label: "Wallpapers", component: wallpapersPage }
        })
    readonly property var tabs: (cfg.tabs ?? ["calendar", "clock", "media", "wallpapers"]).filter(t => pages[t] !== undefined)
    property int tab: 0
    function switchTab(step: int) {
        if (tabs.length > 0)
            tab = (tab + step + tabs.length) % tabs.length;
    }
    function showTab(name: string) {
        const i = tabs.indexOf(name);
        if (i >= 0)
            tab = i;
    }

    // `grimshell ipc dashboard open <tab>`
    onWantedChanged: if (wanted && Shell.dashboardTab !== "") {
        showTab(Shell.dashboardTab);
        Shell.dashboardTab = "";
    }

    visible: wanted || card.opacity > 0.01
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "grimshell-dashboard"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // after "Change" (the folder dialog closes the dashboard), come back to it
    Connections {
        target: Wallpaper
        function onFolderPicked() {
            if (Shell.screen === win.modelData || Shell.screen === null) {
                win.showTab("wallpapers");
                Shell.show("dashboard", win.modelData);
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.close()
    }

    Surface {
        id: card

        width: Math.min(win.cfg.width ?? 860, win.width - win.gap * 2)
        height: Math.min(win.cfg.height ?? 580, win.height - win.gap * 2)
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.gap + (win.wanted ? 0 : -24)
        opacity: win.wanted ? 1 : 0
        scale: win.wanted ? 1 : 0.98
        transformOrigin: Item.Top
        Behavior on y {
            NumberAnimation {
                duration: Theme.durSlow
                easing.type: Theme.springEasing
                easing.overshoot: Theme.springOvershoot * 0.8
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.durNormal
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        Item {
            anchors.fill: parent
            focus: win.wanted
            Keys.onEscapePressed: Shell.close()
            Keys.onLeftPressed: win.switchTab(-1)
            Keys.onRightPressed: win.switchTab(1)
            Keys.onTabPressed: win.switchTab(1)
            Keys.onBacktabPressed: win.switchTab(-1)

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // ---- tab line
                Item {
                    id: tabsLine
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    property real ulX: 0
                    property real ulW: 0

                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 28
                        Repeater {
                            model: win.tabs
                            delegate: Text {
                                id: t
                                required property string modelData
                                required property int index
                                readonly property bool current: win.tab === index
                                text: win.pages[modelData].label
                                color: current ? Theme.text : tMouse.containsMouse ? Theme.textDim : Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                font.letterSpacing: 0.5
                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durNormal
                                    }
                                }
                                Binding {
                                    when: t.current
                                    target: tabsLine
                                    property: "ulX"
                                    value: tabRow.x + t.x
                                }
                                Binding {
                                    when: t.current
                                    target: tabsLine
                                    property: "ulW"
                                    value: t.width
                                }
                                MouseArea {
                                    id: tMouse
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.tab = t.index
                                }
                            }
                        }
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Theme.line
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        x: tabsLine.ulX
                        width: tabsLine.ulW
                        height: 1.5
                        radius: 1
                        color: Theme.primary
                        Behavior on x {
                            NumberAnimation {
                                duration: Theme.durSlow
                                easing.type: Theme.springEasing
                                easing.overshoot: Theme.springOvershoot
                            }
                        }
                        Behavior on width {
                            NumberAnimation {
                                duration: Theme.durSlow
                                easing.type: Theme.springEasing
                                easing.overshoot: Theme.springOvershoot
                            }
                        }
                    }
                }

                // ---- pages, side by side; the strip slides
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    Row {
                        id: strip
                        x: -win.tab * parent.width
                        height: parent.height
                        Behavior on x {
                            NumberAnimation {
                                duration: Theme.durSlow
                                easing.type: Theme.easing
                            }
                        }
                        Repeater {
                            model: win.tabs
                            delegate: Loader {
                                required property string modelData
                                width: strip.parent.width
                                height: strip.height
                                sourceComponent: win.pages[modelData].component
                            }
                        }
                    }
                }

                // ---- key hints
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Theme.line
                    }
                    Text {
                        anchors.centerIn: parent
                        text: win.tabs.length > 1 ? "←/→  switch tab     esc  close" : "esc  close"
                        color: Theme.textFaint
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny + 1
                    }
                }
            }
        }
    }

    Component {
        id: calendarPage
        CalendarPage {}
    }
    Component {
        id: clockPage
        ClockPage {}
    }
    Component {
        id: mediaPage
        MediaPage {}
    }
    Component {
        id: wallpapersPage
        WallpapersPage {
            screenName: win.modelData.name
        }
    }
}
