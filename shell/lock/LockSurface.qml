import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.components
import "../lib/strftime.js" as Strftime

// One screen of the lock: the current wallpaper (blurred, dimmed, slightly
// zoomed), clock, password box, and log out / restart / shut down.
// Locking eases into this from the plain wallpaper; unlocking eases back out
// to the plain wallpaper, so it lands seamlessly on the desktop behind.
WlSessionLockSurface {
    id: surface

    readonly property var cfg: Config.data.lock ?? ({})
    // false while easing in and while easing out
    property bool shown: false
    readonly property int dur: Theme.durSlow * 2
    property string armed: ""

    color: Theme.background

    Component.onCompleted: Qt.callLater(() => surface.shown = true)
    Connections {
        target: Lock
        function onUnlockingChanged() {
            if (Lock.unlocking) {
                surface.shown = false;
                leave.restart();
            }
        }
        function onFailed() {
            shake.restart();
        }
        function onLockedChanged() {
            if (Lock.locked)
                surface.shown = true;
        }
    }
    Timer {
        id: leave
        interval: surface.dur + 40
        onTriggered: Lock.finish()
    }

    // ------------------------------------------------------------------ wallpaper
    readonly property string path: Wallpaper.pathFor(screen?.name ?? "")
    readonly property real dpr: screen?.devicePixelRatio ?? 1

    Image {
        id: wall
        anchors.fill: parent
        source: !surface.path ? "" : Wallpaper.fit === "center" ? "file://" + surface.path : ImageCache.url(surface.path, (surface.screen?.width ?? 1920) * surface.dpr, (surface.screen?.height ?? 1080) * surface.dpr, true)
        fillMode: ({
                fill: Image.PreserveAspectCrop,
                fit: Image.PreserveAspectFit,
                center: Image.Pad,
                stretch: Image.Stretch
            })[Wallpaper.fit] ?? Image.PreserveAspectCrop
        asynchronous: false
        cache: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wall
        visible: wall.status === Image.Ready
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: surface.shown ? (surface.cfg.blur ?? 0.7) : 0
        brightness: surface.shown ? -(surface.cfg.dim ?? 0.25) : 0
        scale: surface.shown ? 1.06 : 1
        Behavior on blur {
            NumberAnimation {
                duration: surface.dur
                easing.type: Easing.InOutCubic
            }
        }
        Behavior on brightness {
            NumberAnimation {
                duration: surface.dur
                easing.type: Easing.InOutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: surface.dur
                easing.type: Easing.InOutCubic
            }
        }
    }

    // ------------------------------------------------------------------ content
    Item {
        id: content
        anchors.fill: parent
        // 0 = in place, 1 = away (clock up, login down)
        property real away: surface.shown ? 0 : 1
        Behavior on away {
            NumberAnimation {
                duration: surface.dur
                easing.type: Easing.InOutCubic
            }
        }
        opacity: surface.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: surface.dur * 0.7
                easing.type: Theme.easing
            }
        }

        // clock
        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.16 - 40 * content.away
            spacing: 0
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Strftime.format(surface.cfg.time_format ?? "%H:%M", ClockTools.now, Config.clock.locale ?? "")
                color: Theme.text
                font.family: Theme.fontClock
                font.pixelSize: 104
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Strftime.format(surface.cfg.date_format ?? "%A, %d %B", ClockTools.now, Config.clock.locale ?? "")
                color: Theme.textDim
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize + 5
            }
        }

        // avatar + password
        ColumnLayout {
            id: login
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: shakeX
            y: parent.height * 0.56 + 40 * content.away
            width: 300
            spacing: 14
            property real shakeX: 0

            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 72
                implicitHeight: 72
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Theme.surfaceHigh
                    visible: avatar.status !== Image.Ready
                    Text {
                        anchors.centerIn: parent
                        text: (Quickshell.env("USER") ?? "?").charAt(0).toUpperCase()
                        color: Theme.text
                        font.family: Theme.fontUi
                        font.pixelSize: 30
                        font.weight: Font.DemiBold
                    }
                }
                Image {
                    id: avatar
                    anchors.fill: parent
                    visible: false
                    source: {
                        const p = surface.cfg.avatar ?? "~/.face";
                        return p ? "file://" + p.replace(/^~/, Quickshell.env("HOME") ?? "") : "";
                    }
                    sourceSize: Qt.size(144, 144)
                    fillMode: Image.PreserveAspectCrop
                }
                MultiEffect {
                    anchors.fill: parent
                    source: avatar
                    visible: avatar.status === Image.Ready
                    maskEnabled: true
                    maskSource: avatarMask
                }
                Rectangle {
                    id: avatarMask
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Quickshell.env("USER") ?? ""
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSize + 2
                font.weight: Font.DemiBold
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 44
                radius: height / 2
                color: Qt.alpha(Theme.backgroundAlt, 0.72)
                border.width: 1
                border.color: Lock.messageIsError && Lock.message ? Qt.alpha(Theme.error, 0.7) : input.activeFocus ? Theme.accentLine : Theme.popupBorder
                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.durFast
                    }
                }

                TextInput {
                    id: input
                    anchors.left: parent.left
                    anchors.right: go.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 18
                    anchors.rightMargin: 8
                    focus: true
                    enabled: !Lock.busy && !Lock.unlocking
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    passwordMaskDelay: 0
                    color: Theme.text
                    selectionColor: Theme.accentSoft
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize + 1
                    font.letterSpacing: 2
                    clip: true
                    onTextChanged: if (Lock.buffer !== text)
                        Lock.buffer = text
                    onAccepted: Lock.submit()
                    Keys.onEscapePressed: Lock.buffer = ""
                    Connections {
                        target: Lock
                        function onBufferChanged() {
                            if (input.text !== Lock.buffer)
                                input.text = Lock.buffer;
                        }
                    }
                    // typing on any screen goes here
                    Component.onCompleted: forceActiveFocus()

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: Lock.busy ? "Checking…" : "Password"
                        color: Theme.textFaint
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontSize + 1
                    }
                }
                IconButton {
                    id: go
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    size: 32
                    framed: false
                    icon: Lock.busy ? "hourglass_top" : "arrow_forward"
                    active: input.text !== ""
                    onClicked: Lock.submit()
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 18
                text: Lock.message
                color: Lock.messageIsError ? Theme.error : Theme.textDim
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontSizeSmall
            }
        }

        SequentialAnimation {
            id: shake
            NumberAnimation { target: login; property: "shakeX"; to: -12; duration: 50 }
            NumberAnimation { target: login; property: "shakeX"; to: 10; duration: 70 }
            NumberAnimation { target: login; property: "shakeX"; to: -6; duration: 60 }
            NumberAnimation { target: login; property: "shakeX"; to: 0; duration: 60 }
        }

        // power buttons (press twice)
        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 28
            spacing: 10
            Repeater {
                model: (Array.isArray(surface.cfg.actions) ? surface.cfg.actions : ["logout", "reboot", "poweroff"]).filter(a => Power.known[a] && a !== "lock")
                delegate: Rectangle {
                    id: btn
                    required property string modelData
                    readonly property bool isArmed: surface.armed === modelData
                    width: isArmed ? label.implicitWidth + 58 : 44
                    height: 44
                    radius: 22
                    color: isArmed ? Qt.alpha(Theme.error, 0.22) : mouse.containsMouse ? Qt.alpha(Theme.backgroundAlt, 0.9) : Qt.alpha(Theme.backgroundAlt, 0.6)
                    border.width: 1
                    border.color: isArmed ? Qt.alpha(Theme.error, 0.6) : Theme.popupBorder
                    clip: true
                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durNormal
                            easing.type: Theme.easing
                        }
                    }
                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: Power.known[btn.modelData].icon
                            size: 20
                            color: btn.isArmed || mouse.containsMouse ? Theme.error : Theme.text
                        }
                        Text {
                            id: label
                            anchors.verticalCenter: parent.verticalCenter
                            visible: btn.isArmed
                            text: `Again to ${Power.known[btn.modelData].label.toLowerCase()}`
                            color: Theme.error
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (surface.armed === btn.modelData) {
                                surface.armed = "";
                                Power.exec(btn.modelData);
                            } else {
                                surface.armed = btn.modelData;
                                disarm.restart();
                            }
                        }
                    }
                }
            }
        }
        Timer {
            id: disarm
            interval: 4000
            onTriggered: surface.armed = ""
        }
    }
}
