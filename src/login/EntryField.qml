import QtQuick
import QtQuick.Controls.Basic

// A rounded text field that stays readable on any background.
TextField {
    id: field

    // Only the Tab key brings the blue line; otherwise the text cursor shows where you type.
    readonly property bool visualFocus: activeFocus && (focusReason === Qt.TabFocusReason || focusReason === Qt.BacktabFocusReason)
    property real zoom: 1

    Accessible.name: placeholderText
    color: "@color.text@"
    font.pixelSize: 15 * zoom
    height: 46 * zoom
    leftPadding: 20 * zoom
    placeholderTextColor: "@color.textDim@"
    rightPadding: 20 * zoom
    selectByMouse: true
    selectedTextColor: "#FFFFFF"
    selectionColor: "@color.accentFill@"
    verticalAlignment: TextInput.AlignVCenter

    background: Rectangle {
        border.color: field.visualFocus ? "@color.accent@" : Qt.rgba(1, 1, 1, 0.12)
        border.width: field.visualFocus ? 1.5 : 1
        color: field.activeFocus ? Qt.rgba(0.17, 0.17, 0.18, 0.82) : Qt.rgba(0.1, 0.1, 0.11, 0.82)
        radius: height / 2

        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }
    }
}
