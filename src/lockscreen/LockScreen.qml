import QtQuick

// KScreenLocker loads this file. It shows our lock screen, or KDE's own when ours cannot be loaded, for example
// after a big Plasma update. Keep it this small: KDE's emergency screen, which would come next, may not unlock.
Item {
    id: root

    // Set by KScreenLocker
    property bool debug: false
    property bool viewVisible: false

    implicitHeight: 600
    implicitWidth: 800

    Loader {
        id: ours

        anchors.fill: parent
        focus: status === Loader.Ready
        source: "SantAura.qml"

        onLoaded: item.viewVisible = Qt.binding(() => root.viewVisible)
    }

    Loader {
        active: ours.status === Loader.Error
        anchors.fill: parent
        focus: active
        source: "file:///usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/LockScreen.qml"

        onLoaded: item.viewVisible = Qt.binding(() => root.viewVisible)
    }
}
