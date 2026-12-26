import QtQuick
import QtQuick.Controls.Basic

// A small rounded list to pick one entry from.
Menu {
    id: list

    property int current: -1
    property var names: []
    property real zoom: 1
    // The height is only known after opening, but the place to open at is needed before.
    readonly property real fullHeight: names.length * 36 * zoom + topPadding + bottomPadding

    signal chosen(int index)

    padding: 6 * zoom
    popupType: Popup.Item
    width: 220 * zoom

    background: Rectangle {
        border.color: Qt.rgba(1, 1, 1, @opacity.border@)
        border.width: 1
        color: "@color.raised@"
        radius: @radius.menu@
    }
    enter: Transition {
        NumberAnimation {
            duration: 140
            easing.type: Easing.OutCubic
            from: 0
            property: "opacity"
            to: 1
        }
    }
    exit: Transition {
        NumberAnimation {
            duration: 100
            property: "opacity"
            to: 0
        }
    }

    Instantiator {
        model: list.names

        delegate: MenuItem {
            id: entry

            required property int index
            required property string modelData

            height: 36 * list.zoom
            text: modelData

            background: Rectangle {
                color: entry.highlighted ? "@color.accentFill@" : "transparent"
                radius: @radius.control@ - 1
            }
            contentItem: Text {
                color: entry.highlighted ? "#FFFFFF" : "@color.text@"
                elide: Text.ElideRight
                font.pixelSize: 14 * list.zoom
                font.weight: entry.index === list.current ? Font.DemiBold : Font.Normal
                leftPadding: 6 * list.zoom
                text: entry.text
                textFormat: Text.PlainText
                verticalAlignment: Text.AlignVCenter
            }

            onTriggered: list.chosen(index)
        }

        onObjectAdded: (index, object) => list.insertItem(index, object)
        onObjectRemoved: (index, object) => list.removeItem(object)
    }
}
