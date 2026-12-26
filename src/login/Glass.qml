import QtQuick
import QtQuick.Effects

// Frosted glass: the picture behind it, blurred and cut to a rounded shape, below a see-through grey. The grey makes
// a bright picture darker and a dark one lighter, so the box fits both and light text on it stays readable.
Item {
    id: glass

    property Item backdrop: null
    property color line: Qt.rgba(1, 1, 1, 0.2)
    property real lineWidth: 1
    property real shade: 0 // how much the page darkens the picture
    property color tint: Qt.rgba(0.24, 0.24, 0.26, 0.5)

    // Effects need a graphics card.
    readonly property bool clear: backdrop !== null && GraphicsInfo.api !== GraphicsInfo.Software
    readonly property int spread: 48

    // The place of the glass in the picture. The names before mapToItem make it follow when the page is laid out again.
    function place() {
        const above = parent?.parent ?? null;
        return [x, y, parent?.x, parent?.y, above?.x, above?.y, backdrop.width, backdrop.height] && mapToItem(backdrop, 0, 0);
    }

    Accessible.ignored: true

    ShaderEffectSource {
        id: picture

        readonly property point corner: glass.clear ? glass.place() : Qt.point(0, 0)

        anchors.fill: parent
        anchors.margins: -glass.spread
        sourceItem: glass.clear ? glass.backdrop : null
        sourceRect: Qt.rect(corner.x - glass.spread, corner.y - glass.spread, width, height)
        visible: false
    }

    Item {
        id: shape

        anchors.fill: picture
        layer.enabled: glass.clear
        layer.smooth: true
        visible: false

        Rectangle {
            anchors.fill: parent
            anchors.margins: glass.spread
            radius: height / 2
        }
    }

    MultiEffect {
        anchors.fill: picture
        autoPaddingEnabled: false
        blur: 1
        blurEnabled: true
        blurMax: glass.spread
        maskEnabled: true
        maskSource: shape
        maskSpreadAtMin: 1
        maskThresholdMin: 0.5
        saturation: 0.2
        source: picture
        visible: glass.clear
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.03, 0.03, 0.05, glass.shade)
        radius: height / 2
        visible: glass.clear
    }

    Rectangle {
        anchors.fill: parent
        border.color: glass.line
        border.width: glass.lineWidth
        color: glass.clear ? glass.tint : Qt.rgba(glass.tint.r, glass.tint.g, glass.tint.b, 0.82)
        radius: height / 2
    }
}
