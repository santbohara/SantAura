import QtQuick
import org.kde.kirigami as Kirigami

// Shown between the login screen and the desktop. The background is the Sant Aura Dark wallpaper,
// so the desktop appears behind the logo without a jump.
Rectangle {
    id: root

    // Set by KDE: goes from 1 to 6 while the desktop loads, then the window closes by itself.
    property int stage

    readonly property bool animated: Kirigami.Units.longDuration > 1
    readonly property int unit: Kirigami.Units.gridUnit

    color: "#07080C"

    Image {
        id: wallpaper

        anchors.fill: parent
        Accessible.ignored: true
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        opacity: root.animated ? 0 : 1
        source: "../../../../../wallpapers/SantauraDark/contents/images/3840x2400.jpg"
        sourceSize: Qt.size(width * Screen.devicePixelRatio, 0)

        OpacityAnimator on opacity {
            duration: 350
            easing.type: Easing.OutCubic
            from: 0
            running: root.animated && wallpaper.status === Image.Ready
            to: 1
        }
    }

    Image {
        id: logo

        // In the dark area below the blue arc, where the logo is easy to see.
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.top
        anchors.verticalCenterOffset: parent.height * 0.72
        Accessible.ignored: true
        asynchronous: true
        opacity: root.animated ? 0 : 1
        source: "file:///usr/share/icons/hicolor/scalable/places/start-here.svg"
        sourceSize: Qt.size(root.unit * 5, root.unit * 5)

        ParallelAnimation {
            running: root.animated && logo.status === Image.Ready

            OpacityAnimator {
                duration: 450
                easing.type: Easing.OutCubic
                from: 0
                target: logo
                to: 1
            }
            ScaleAnimator {
                duration: 600
                easing.type: Easing.OutCubic
                from: 0.92
                target: logo
                to: 1
            }
        }
    }

    // How far the desktop has loaded.
    Rectangle {
        id: track

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: logo.verticalCenter
        anchors.topMargin: root.unit * 5
        Accessible.name: i18nd("plasma_lookandfeel_org.kde.lookandfeel", "Loading")
        Accessible.role: Accessible.ProgressBar
        color: Qt.rgba(1, 1, 1, 0.14)
        height: 3
        radius: height / 2
        width: root.unit * 8

        Rectangle {
            color: "@color.text@"
            height: parent.height
            radius: parent.radius
            width: Math.max(height, parent.width * Math.min(root.stage, 6) / 6)

            Behavior on width {
                enabled: root.animated

                NumberAnimation {
                    duration: 500
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
