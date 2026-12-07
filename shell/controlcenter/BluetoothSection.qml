import QtQuick
import QtQuick.Layouts
import qs.services
import qs.theme
import qs.components

// Bluetooth: on/off in the header; devices (connected → paired → nearby).
// Click: connect / disconnect / pair; right click: forget.
Section {
    id: root

    title: "Bluetooth"
    summary: BluetoothState.connected.length > 0 ? `${BluetoothState.connected.length} connected` : BluetoothState.summary
    collapsed: Shell.isCollapsed("bluetooth")
    onToggleRequested: {
        Shell.toggleCollapsed("bluetooth");
        BluetoothState.setDiscovering(Shell.isCollapsed("bluetooth") === false);
    }
    shown: BluetoothState.available

    headerExtra: Toggle {
        checked: BluetoothState.enabled
        anchors.verticalCenter: parent.verticalCenter
        onToggled: v => BluetoothState.setEnabled(v)
    }

    Text {
        visible: !BluetoothState.enabled || BluetoothState.sorted.length === 0
        Layout.columnSpan: root.columns
        Layout.margins: 8
        text: !BluetoothState.enabled ? "Bluetooth is off" : BluetoothState.discovering ? "Searching…" : "No devices"
        color: Theme.textFaint
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontSizeSmall
    }

    Repeater {
        model: BluetoothState.enabled ? BluetoothState.sorted.slice(0, Config.data.control_center?.max_devices ?? 8) : []
        delegate: ListRow {
            id: dev
            required property var modelData
            Layout.preferredWidth: 1
            icon: BluetoothState.deviceIcon(modelData)
            selected: modelData.connected
            title: modelData.name
            subtitle: modelData.connected ? (modelData.batteryAvailable ? `Connected · battery ${Math.round(modelData.battery * 100)}%` : "Connected") : modelData.pairing ? "Pairing…" : modelData.paired ? "Paired" : "Available"
            onClicked: b => {
                if (b === "right" && modelData.paired)
                    modelData.forget();
                else
                    BluetoothState.activate(modelData);
            }
            MaterialIcon {
                visible: dev.modelData.connected && dev.modelData.batteryAvailable
                icon: `battery_${Math.min(6, Math.round(dev.modelData.battery * 6))}_bar`
                size: 16
                rotation: 90
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
