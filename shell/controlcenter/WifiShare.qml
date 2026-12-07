import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.theme
import qs.components

// A QR code to join a saved Wi-Fi network from a phone: reads the saved
// password from NetworkManager (nmcli) and draws a standard WIFI: code with
// qrencode. The image lives in $XDG_RUNTIME_DIR (memory, private to you) and
// is deleted when the code is hidden.
ColumnLayout {
    id: root

    property string ssid: ""
    property bool secured: true
    signal closeRequested

    readonly property string file: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/grimshell-wifi-qr.png"
    property string phase: "loading" // loading | ready | error
    property string message: ""
    property int stamp: 0
    // scanners need strong contrast: the theme's lightest and darkest colours
    readonly property bool textIsLight: Theme.text.hslLightness > Theme.backgroundDeep.hslLightness
    readonly property color light: textIsLight ? Theme.text : Theme.backgroundDeep
    readonly property color dark: textIsLight ? Theme.backgroundDeep : Theme.text
    function hex6(c): string {
        const two = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return two(c.r) + two(c.g) + two(c.b);
    }

    spacing: 6

    function make() {
        phase = "loading";
        gen.running = false;
        gen.running = true;
    }
    onSsidChanged: if (ssid)
        make()
    Component.onDestruction: Quickshell.execDetached(["rm", "-f", file])

    Process {
        id: gen
        command: ["sh", "-c", `
ssid="$1"; out="$2"; secured="$3"; fg="$4"; bg="$5"
conn=""
IFS='
'
for c in $(nmcli -t -g NAME,TYPE connection show | sed -n 's/:802-11-wireless$//p'); do
  [ "$(nmcli -g 802-11-wireless.ssid connection show id "$c" 2>/dev/null)" = "$ssid" ] && { conn="$c"; break; }
done
pass=""
if [ -n "$conn" ]; then
  pass=$(nmcli -s -g 802-11-wireless-security.psk connection show id "$conn" 2>/dev/null)
fi
if [ "$secured" = 1 ] && [ -z "$pass" ]; then
  echo "error:Couldn't read the saved password for this network"; exit 0
fi
command -v qrencode >/dev/null || { echo "error:qrencode isn't installed"; exit 0; }
esc() { printf '%s' "$1" | sed 's/[\\\\;,:"]/\\\\&/g'; }
if [ "$secured" = 1 ]; then t=WPA; else t=nopass; fi
qrencode -t PNG -s 8 -m 2 --foreground="$fg" --background="$bg" -o "$out" "WIFI:T:$t;S:$(esc "$ssid");P:$(esc "$pass");;" && echo ok || echo "error:qrencode failed"
`, "grimshell-wifi-qr", root.ssid, root.file, root.secured ? "1" : "0", root.hex6(root.dark), root.hex6(root.light)]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim();
                if (out === "ok") {
                    root.stamp++;
                    root.phase = "ready";
                } else {
                    root.phase = "error";
                    root.message = out.replace(/^error:/, "") || "Couldn't make the code";
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "Scan to join " + root.ssid
            elide: Text.ElideRight
            color: Theme.textDim
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontSizeSmall
        }
        IconButton {
            framed: false
            size: 24
            iconSize: 15
            icon: "close"
            tooltip: "Hide"
            onClicked: root.closeRequested()
        }
    }

    Rectangle {
        Layout.alignment: Qt.AlignHCenter
        visible: root.phase === "ready"
        // the quiet zone around the code, in its light colour
        implicitWidth: 196
        implicitHeight: 196
        radius: Theme.radiusSm + 2
        color: root.light
        Image {
            anchors.fill: parent
            anchors.margins: 6
            source: root.phase === "ready" ? "file://" + root.file + "?" + root.stamp : ""
            cache: false
            smooth: false
            fillMode: Image.PreserveAspectFit
        }
    }
    Text {
        Layout.fillWidth: true
        visible: root.phase !== "ready"
        text: root.phase === "loading" ? "Making the code…" : root.message
        wrapMode: Text.Wrap
        color: root.phase === "error" ? Theme.error : Theme.textMuted
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontSizeSmall
    }
}
