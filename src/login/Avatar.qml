import QtQuick
import QtQuick.Effects

// The account picture in a circle, or the first letter of the name when there is none.
Item {
    id: avatar

    property string name
    property url picture

    // Without a graphics card the picture cannot be cut to a circle, so the letter stays.
    readonly property bool usable: photo.status === Image.Ready && GraphicsInfo.api !== GraphicsInfo.Software

    Accessible.ignored: true

    Rectangle {
        anchors.fill: parent
        border.color: Qt.rgba(1, 1, 1, 0.14)
        border.width: 1
        color: "@color.control@"
        radius: width / 2
        visible: !avatar.usable

        Text {
            anchors.centerIn: parent
            color: "@color.text@"
            font.pixelSize: avatar.height * 0.42
            text: avatar.name.charAt(0).toUpperCase()
            textFormat: Text.PlainText
        }
    }

    Image {
        id: photo

        anchors.fill: parent
        asynchronous: true
        autoTransform: true
        fillMode: Image.PreserveAspectCrop
        source: avatar.picture
        sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
        visible: false
    }

    Rectangle {
        id: circle

        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        radius: width / 2
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        maskEnabled: true
        maskSource: circle
        maskSpreadAtMin: 1
        maskThresholdMin: 0.5
        source: photo
        visible: avatar.usable
    }
}
