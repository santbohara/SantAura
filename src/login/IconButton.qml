import QtQuick
import QtQuick.Controls.Basic

// A round button with a picture and, if it has one, a caption below.
AbstractButton {
    id: button

    property color fill: Qt.rgba(1, 1, 1, 0.08)
    property url picture
    property bool showLabel: false
    property real size: 44

    Accessible.name: text
    focusPolicy: Qt.TabFocus
    hoverEnabled: true
    implicitHeight: size + (showLabel ? caption.height + size * 0.2 : 0)
    implicitWidth: showLabel ? Math.max(size, caption.implicitWidth) : size
    opacity: enabled ? 1 : 0.4

    Keys.onEnterPressed: click()
    Keys.onReturnPressed: click()

    Rectangle {
        id: circle

        anchors.horizontalCenter: parent.horizontalCenter
        border.color: "@color.accent@"
        border.width: button.visualFocus ? 2 : 0
        color: button.fill
        height: button.size
        radius: height / 2
        scale: button.down ? 0.94 : 1
        width: button.size

        Behavior on scale {
            NumberAnimation {
                duration: 100
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(1, 1, 1, button.down ? 0.14 : button.hovered ? 0.09 : 0)
            radius: parent.radius

            Behavior on color {
                ColorAnimation {
                    duration: 120
                }
            }
        }

        Image {
            anchors.centerIn: parent
            Accessible.ignored: true
            source: button.picture
            sourceSize: Qt.size(button.size * 0.5, button.size * 0.5)
        }
    }

    Text {
        id: caption

        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        Accessible.ignored: true
        color: "@color.text@"
        font.pixelSize: button.size * 0.28
        layer.enabled: button.showLabel && GraphicsInfo.api !== GraphicsInfo.Software
        renderType: Text.CurveRendering
        text: button.text
        textFormat: Text.PlainText
        visible: button.showLabel

        layer.effect: SoftShadow {}
    }
}
