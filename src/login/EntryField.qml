import QtQuick
import QtQuick.Controls.Basic

// A rounded text field that stays readable on any background.
TextField {
    id: field

    // Only the Tab key brings the blue line; otherwise the text cursor shows where you type.
    readonly property bool visualFocus: activeFocus && (focusReason === Qt.TabFocusReason || focusReason === Qt.BacktabFocusReason)
    property Item backdrop: null // the picture behind the page
    property real shade: 0 // how much the page darkens it
    property real zoom: 1

    Accessible.name: placeholderText
    color: "#FFFFFF"
    font.pixelSize: 15 * zoom
    height: 46 * zoom
    leftPadding: 20 * zoom
    placeholderTextColor: Qt.rgba(1, 1, 1, 0.78)
    rightPadding: 20 * zoom
    selectByMouse: true
    selectedTextColor: "#FFFFFF"
    selectionColor: "@color.accentFill@"
    verticalAlignment: TextInput.AlignVCenter

    background: Glass {
        backdrop: field.backdrop
        line: field.visualFocus ? "@color.accent@" : Qt.rgba(1, 1, 1, 0.2)
        lineWidth: field.visualFocus ? 1.5 : 1
        shade: field.shade
    }
}
