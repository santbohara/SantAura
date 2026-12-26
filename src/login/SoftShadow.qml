import QtQuick
import QtQuick.Effects

// Keeps light text readable on a bright picture. Use it as layer.effect; on a dark one it cannot be seen.
// Text in a layer needs Text.CurveRendering, or its letters get coloured edges.
MultiEffect {
    autoPaddingEnabled: true
    shadowBlur: 0.7
    shadowColor: Qt.rgba(0, 0, 0, 0.55)
    shadowEnabled: true
    shadowVerticalOffset: 1
}
