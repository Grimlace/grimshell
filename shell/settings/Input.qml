import QtQuick
import qs.theme

// Single-line text field for the settings window. Shows `value`; emits
// committed(text) on Enter or when it loses focus (only if it changed).
Rectangle {
    id: root

    property string value
    property string placeholder
    property bool mono: false
    property bool bad: false
    property bool selectOnFocus: false
    property alias editing: input.activeFocus
    readonly property alias text: input.text
    signal committed(string text)
    signal edited(string text)

    implicitWidth: 220
    implicitHeight: 32
    radius: Theme.radiusSm + 2
    color: Theme.surface
    border.width: 1
    border.color: bad ? Theme.error : input.activeFocus ? Theme.accentLine : Theme.frame

    onValueChanged: if (!input.activeFocus)
        input.text = value
    Component.onCompleted: input.text = value

    function commit() {
        if (input.text !== value)
            committed(input.text);
    }
    function clear() {
        input.text = "";
    }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text
        selectionColor: Theme.accentSoft
        selectedTextColor: Theme.text
        font.family: root.mono ? Theme.fontMono : Theme.fontUi
        font.pixelSize: Theme.fontSize - 0.5
        clip: true
        selectByMouse: true
        onAccepted: {
            root.commit();
            focus = false;
        }
        onActiveFocusChanged: {
            if (!activeFocus)
                root.commit();
            else if (root.selectOnFocus)
                selectAll();
        }
        onTextEdited: root.edited(text)
        Keys.onEscapePressed: {
            text = root.value;
            focus = false;
        }

        Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: input.text === ""
            text: root.placeholder
            color: Theme.textFaint
            font: input.font
            elide: Text.ElideRight
        }
    }
}
