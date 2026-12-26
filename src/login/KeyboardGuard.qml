import QtQuick
import QtQuick.VirtualKeyboard

// Qt's on-screen keyboard opens a window of its own and takes the typing away, unless the page has a place for it.
// Some SDDM settings switch it on for every theme, so this gives it a place that is never shown.
InputPanel {
    visible: false
}
