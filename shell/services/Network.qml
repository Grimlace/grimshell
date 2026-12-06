pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

// NetworkManager via Quickshell.Networking: summary for the bar plus the
// Wi-Fi list for the control center.
Singleton {
    id: root

    readonly property var devices: Networking.devices?.values ?? []
    readonly property var wifiDevice: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wiredDevice: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifiNetwork: wifiDevice?.networks?.values?.find(n => n.connected) ?? null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiAvailable: wifiDevice !== null && Networking.wifiHardwareEnabled
    readonly property bool wired: wiredDevice !== null
    readonly property bool connected: wired || wifiNetwork !== null
    readonly property real signal: strength(wifiNetwork)
    readonly property string name: wired ? (wiredDevice?.name ?? "Wired") : (wifiNetwork?.name ?? "")

    // Visible networks: connected first, then known, then by signal.
    readonly property var networks: (wifiDevice?.networks?.values ?? []).filter(n => n.name).slice().sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (strength(b) - strength(a)))

    // Scan while something (the control center) wants a fresh list.
    property int scanRequests: 0
    Binding {
        when: root.wifiDevice !== null
        target: root.wifiDevice
        property: "scannerEnabled"
        value: root.scanRequests > 0 && root.wifiEnabled
    }

    readonly property string icon: wired ? "lan" : !wifiEnabled ? "wifi_off" : !wifiNetwork ? "signal_wifi_statusbar_not_connected" : signalIcon(signal)
    readonly property string summary: wired ? `Wired · ${name}` : wifiNetwork ? `${name} · ${Math.round(signal * 100)}%` : wifiEnabled ? "Disconnected" : "Wi-Fi off"

    // 0..1 (some backends report 0..100)
    function strength(n): real {
        const s = n?.signalStrength ?? 0;
        return s > 1 ? s / 100 : s;
    }
    function signalIcon(s: real): string {
        return s > 0.66 ? "wifi" : s > 0.33 ? "wifi_2_bar" : "wifi_1_bar";
    }
    function secured(n): bool {
        return (n?.security ?? WifiSecurityType.Open) !== WifiSecurityType.Open;
    }
    function setWifiEnabled(on: bool) {
        Networking.wifiEnabled = on;
    }
    // Known or open networks connect directly; others need a password.
    function needsPassword(n): bool {
        return !n.known && secured(n);
    }
    function connect(n, password) {
        if (password)
            n.connectWithPsk(password);
        else
            n.connect();
    }
}
