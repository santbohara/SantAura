pragma ComponentBehavior: Bound

import QtQuick
import org.kde.breeze.components as Breeze
import org.kde.kirigami as Kirigami
import org.kde.kscreenlocker as ScreenLocker
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.private.accessibility
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.private.sessions
import org.kde.plasma.workspace.components as Workspace
import org.kde.plasma.workspace.keyboardlayout as Keyboards

// The lock screen, with the look of the login screen. KScreenLocker provides authenticator, config, wallpaper and the
// user's name and picture; it alone decides when the session opens. The steps between it and this page are those of
// KDE's LockScreenUi.qml and MainBlock.qml in Plasma 6.8 (GPL-2.0-or-later, Aleix Pol Gonzalez, David Edmundson,
// Kristen McWilliam). Compare them again before allowing a newer Plasma in scripts/session-env.sh.
Item {
    id: root

    // From sending a password until the answer. After a wrong one the system waits, usually 2 seconds. What is
    // entered in that time is queued and sent afterwards; it is selected, so typing again replaces it.
    property bool checking: false
    property bool expectingPrompt: false
    property string notification
    property bool passwordVisible: true
    property Item picture: null
    property string queued
    property bool refused: false
    property string readerError
    property string sent
    property bool showPrompt: false
    property bool viewVisible: false
    property bool withoutPassword: false

    readonly property string kde: "file:///usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/"
    readonly property real dim: 0.3
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
    readonly property real zoom: Math.max(0.8, Math.min(2, height / 1200))

    function clearPassword() {
        PasswordSync.password = "";
        password.shown = false;
        queued = "";
        password.forceActiveFocus();
    }

    function handleMessage(message) {
        if (!message) {
            return;
        }
        if (!notification) {
            notification = message;
        } else if (!notification.includes(message)) {
            notification += "\n" + message;
        }
        screen.uiVisible = true;
    }

    function refuse() {
        refused = true;
        if (password.text === sent) { // otherwise the next one is being typed already
            PasswordSync.password = "";
        }
        handleMessage(words("@info:status", "Unlocking failed"));
        forget.restart();
        shake.restart();
    }

    function send(text) {
        checking = true;
        queued = "";
        refused = false;
        sent = text;
        authenticator.respond(text);
    }

    function unlock() {
        password.shown = false;
        if (!checking) {
            send(password.text);
        } else if (password.text !== "") {
            queued = password.text;
            password.selectAll();
        }
    }

    // KDE's own words, so they are translated
    function words(context, message) {
        return i18ndc("plasma_shell_org.kde.plasma.desktop", context, message).replace(/&/g, "");
    }

    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
    Kirigami.Theme.inherit: false

    // Not a binding: with several displays "wallpaper" changes to the next one's as soon as that is set up.
    Component.onCompleted: picture = wallpaper

    Connections {
        function onErrorMessageChanged() {
            root.handleMessage(authenticator.errorMessage);
        }

        function onFailed(kind) {
            if (kind !== 0) { // a fingerprint or smart card reader
                return;
            }
            if (!root.refused) {
                root.refuse();
            }
            root.checking = false;
            authenticator.startAuthenticating();
        }

        function onInfoMessageChanged() {
            root.handleMessage(authenticator.infoMessage);
        }

        function onNoninteractiveError(kind, reader) {
            root.readerError = reader.errorMessage;
            forget.restart();
        }

        function onLoginFailedDelayStarted(kind) {
            if (kind === 0) {
                root.refuse();
            }
        }

        function onPromptChanged() {
            root.handleMessage(authenticator.prompt);
        }

        function onPromptForSecretChanged() {
            if (!authenticator.promptForSecret) {
                return;
            }
            password.shown = false;
            password.forceActiveFocus();
            if (root.checking) { // a second question, such as a code from your phone
                root.checking = false;
                root.clearPassword();
                root.handleMessage(authenticator.promptForSecret);
            } else if (root.showPrompt) {
                root.handleMessage(authenticator.promptForSecret);
            }
            if (root.queued) {
                soon.restart();
            }
        }

        function onSucceeded() {
            // Stops what is still waiting, such as a fingerprint reader
            authenticator.stopAuthenticating();
            if (!root.expectingPrompt || authenticator.hadPrompt) {
                Qt.quit();
            } else {
                root.withoutPassword = true;
                open.forceActiveFocus();
            }
        }

        target: authenticator
    }

    SessionManagement {
        id: session

        onAboutToSuspend: root.clearPassword()
    }

    KeyboardIndicator.KeyState {
        id: capsLock

        key: Qt.Key_CapsLock
    }

    AccessibilityStatus {
        id: accessibility
    }

    MouseArea {
        id: screen

        readonly property bool blockUI: containsMouse && (root.withoutPassword || password.text !== "" || Keyboards.KWinVirtualKeyboard.visible)
        property bool moved: false
        property bool uiVisible: false

        anchors.fill: parent
        cursorShape: uiVisible ? Qt.ArrowCursor : Qt.BlankCursor
        drag.filterChildren: true
        focus: true
        hoverEnabled: true
        opacity: 0

        Component.onCompleted: appear.start()
        // KScreenLocker turns the display off on Escape.
        Keys.onEscapePressed: {
            if (uiVisible) {
                Keyboards.KWinVirtualKeyboard.active = false;
                root.clearPassword();
                uiVisible = false;
            }
        }
        // A letter wakes the page and goes into the field, so you can type at once. Space and Enter only wake it.
        Keys.onPressed: event => {
            uiVisible = true;
            event.accepted = [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key);
        }
        onBlockUIChanged: {
            if (blockUI) {
                fadeoutTimer.stop();
                uiVisible = true;
            } else {
                fadeoutTimer.restart();
            }
        }
        // The first one comes from the window appearing under the pointer.
        onPositionChanged: {
            uiVisible = uiVisible || moved;
            moved = true;
            if (uiVisible && !blockUI) {
                fadeoutTimer.restart();
            }
        }
        onPressed: uiVisible = true
        onUiVisibleChanged: {
            if (uiVisible) {
                Window.window.requestActivate();
                (root.withoutPassword ? open : password).forceActiveFocus();
                authenticator.startAuthenticating();
            } else {
                screen.forceActiveFocus();
                authenticator.stopAuthenticating();
                root.checking = false;
            }
            if (blockUI || !uiVisible) {
                fadeoutTimer.stop();
            } else {
                fadeoutTimer.restart();
            }
        }

        OpacityAnimator on opacity {
            id: appear

            duration: 350
            easing.type: Easing.OutCubic
            from: 0
            running: false
            to: 1
        }

        // Keeps the password check ready for as long as the form is shown.
        Timer {
            interval: 1000
            repeat: true
            running: !authenticator.unlocked && screen.uiVisible

            onTriggered: authenticator.startAuthenticating()
        }

        // KDE's media buttons use this name too.
        Timer {
            id: fadeoutTimer

            interval: 10000

            onTriggered: {
                if (!screen.blockUI) {
                    password.shown = false;
                    screen.uiVisible = false;
                }
            }
        }

        // KScreenLocker asks for the next password a few milliseconds before it can take it.
        Timer {
            id: soon

            interval: 60

            onTriggered: {
                if (root.queued) {
                    root.send(root.queued);
                }
            }
        }

        // If no answer comes, Enter must work again.
        Timer {
            interval: 5000
            running: root.checking

            onTriggered: root.checking = false
        }

        Timer {
            id: forget

            interval: 3000

            onTriggered: {
                root.notification = "";
                root.readerError = "";
            }
        }

        ScreenLocker.ActiveScreenMonitor {
            lockscreenState: ScreenLocker.LockscreenState
            window: screen.Window.window

            onActiveChanged: {
                if (!active) {
                    screen.uiVisible = false;
                }
            }
        }

        // Keeps the text readable on a bright wallpaper.
        Rectangle {
            anchors.fill: parent
            color: "#07080C"
            opacity: screen.uiVisible ? root.dim : 0.05

            Behavior on opacity {
                OpacityAnimator {
                    duration: 250
                }
            }
        }

        Column {
            id: clock

            property date now: new Date()

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: parent.height * 0.1
            layer.enabled: !root.software
            opacity: config.alwaysShowClock && (screen.uiVisible || !config.hideClockWhenIdle) ? 1 : 0
            spacing: 2 * root.zoom

            layer.effect: SoftShadow {}

            Behavior on opacity {
                NumberAnimation {
                    duration: 250
                }
            }

            Timer {
                interval: 1000
                repeat: true
                running: true

                onTriggered: clock.now = new Date()
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                color: "#FFFFFF"
                font.pixelSize: 88 * root.zoom
                font.weight: Font.Light
                renderType: Text.CurveRendering
                text: Qt.locale().toString(clock.now, Qt.locale().timeFormat(Locale.ShortFormat)).replace(/\s*[AaPp]\.?[Mm]\.?$/, "")
                textFormat: Text.PlainText
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                color: "@color.text@"
                font.pixelSize: 18 * root.zoom
                renderType: Text.CurveRendering
                text: Qt.locale().toString(clock.now, Qt.locale().dateFormat(Locale.LongFormat))
                textFormat: Text.PlainText
            }
        }

        Item {
            id: ui

            anchors.fill: parent
            opacity: screen.uiVisible ? 1 : 0
            visible: screen.uiVisible || opacity > 0

            Behavior on opacity {
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.OutCubic
                }
            }

            Column {
                id: form

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: parent.height * 0.6
                spacing: 14 * root.zoom
                width: 300 * root.zoom

                transform: Translate {
                    id: offset
                }

                SequentialAnimation {
                    id: shake

                    NumberAnimation { duration: 50; property: "x"; target: offset; to: -9 * root.zoom }
                    NumberAnimation { duration: 80; property: "x"; target: offset; to: 9 * root.zoom }
                    NumberAnimation { duration: 80; property: "x"; target: offset; to: -5 * root.zoom }
                    NumberAnimation { duration: 90; easing.type: Easing.OutCubic; property: "x"; target: offset; to: 0 }
                }

                Avatar {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 88 * root.zoom
                    name: kscreenlocker_userName || "?"
                    picture: kscreenlocker_userImage ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/") : ""
                    width: height
                }

                Text {
                    color: "#FFFFFF"
                    elide: Text.ElideRight
                    font.pixelSize: 21 * root.zoom
                    font.weight: Font.Medium
                    height: 30 * root.zoom
                    horizontalAlignment: Text.AlignHCenter
                    layer.enabled: !root.software
                    renderType: Text.CurveRendering
                    text: kscreenlocker_userName
                    textFormat: Text.PlainText
                    verticalAlignment: Text.AlignVCenter
                    width: parent.width

                    layer.effect: SoftShadow {}
                }

                // Only there when this computer offers another way than the password.
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8 * root.zoom
                    visible: ways.count > 1 && !root.withoutPassword

                    Repeater {
                        id: ways

                        model: ScreenLocker.AuthenticatorModel

                        delegate: PlasmaComponents.Button {
                            required property bool expectingPrompt
                            required property bool functional
                            required property string iconName
                            required property bool passwordField
                            required property bool showPrompt
                            required property string tooltip
                            required property int type

                            Accessible.name: tooltip
                            PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
                            PlasmaComponents.ToolTip.text: tooltip
                            PlasmaComponents.ToolTip.visible: hovered
                            checked: authenticator.authenticator === type
                            enabled: functional
                            icon.name: iconName

                            Component.onCompleted: {
                                if (checked) {
                                    clicked();
                                }
                            }
                            onClicked: {
                                authenticator.authenticator = type;
                                root.notification = "";
                                root.passwordVisible = passwordField;
                                root.expectingPrompt = expectingPrompt;
                                root.showPrompt = showPrompt;
                            }
                            onFunctionalChanged: {
                                if (!functional) {
                                    root.notification = "";
                                    root.passwordVisible = false;
                                    root.handleMessage(root.words("@info:status", "This authentication method is not functioning correctly. Please try another method, and check your system configuration."));
                                }
                            }
                        }
                    }
                }

                EntryField {
                    id: password

                    property bool shown: false

                    backdrop: root.picture
                    echoMode: shown ? TextInput.Normal : TextInput.Password
                    inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                    passwordCharacter: "●"
                    placeholderText: root.words("@info:placeholder in text field", "Password")
                    rightPadding: 86 * root.zoom
                    shade: root.dim
                    visible: root.passwordVisible && !root.withoutPassword
                    width: parent.width
                    zoom: root.zoom

                    onAccepted: root.unlock()

                    // Typing or an input method would break a plain binding of the text.
                    Binding {
                        property: "text"
                        target: password
                        value: PasswordSync.password
                    }

                    Binding {
                        property: "password"
                        target: PasswordSync
                        value: password.text
                    }

                    IconButton {
                        anchors.right: submit.left
                        anchors.rightMargin: 2 * root.zoom
                        anchors.verticalCenter: parent.verticalCenter
                        fill: "transparent"
                        picture: password.shown ? "icons/hide.svg" : "icons/show.svg"
                        size: 34 * root.zoom
                        text: password.shown ? qsTr("Hide password") : qsTr("Show password")
                        visible: password.text !== ""

                        onClicked: password.shown = !password.shown
                    }

                    IconButton {
                        id: submit

                        anchors.right: parent.right
                        anchors.rightMargin: 5 * root.zoom
                        anchors.verticalCenter: parent.verticalCenter
                        fill: "@color.accentFill@"
                        picture: "icons/arrow.svg"
                        size: 36 * root.zoom
                        text: root.words("@action:button accessible only", "Unlock")

                        onClicked: root.unlock()
                    }
                }

                IconButton {
                    id: open

                    anchors.horizontalCenter: parent.horizontalCenter
                    fill: "@color.accentFill@"
                    picture: "icons/arrow.svg"
                    showLabel: true
                    size: 46 * root.zoom
                    text: root.words("@action:button no-password unlock", "Unlock")
                    visible: root.withoutPassword

                    onClicked: Qt.quit()
                }

                // Its height never changes, so nothing jumps when a message appears.
                Text {
                    readonly property string hint: {
                        const types = authenticator.authenticatorTypes;
                        return types & ScreenLocker.Authenticator.Fingerprint ? root.words("@info:usagetip", "(or scan your fingerprint on the reader)")
                            : types & ScreenLocker.Authenticator.Smartcard ? root.words("@info:usagetip", "(or scan your smartcard)") : "";
                    }
                    readonly property string keys: [capsLock.locked ? root.words("@info:status", "Caps Lock is on") : "",
                        accessibility.slowKeysEnabled ? root.words("@info:status", "Slow Keys are enabled") : ""].filter(String).join(" • ")

                    Accessible.name: text
                    Accessible.role: Accessible.AlertMessage
                    color: keys && !root.notification && !root.readerError ? "@color.neutral@" : "@color.text@"
                    font.pixelSize: 14 * root.zoom
                    height: 40 * root.zoom
                    horizontalAlignment: Text.AlignHCenter
                    layer.enabled: !root.software
                    renderType: Text.CurveRendering
                    text: [root.notification || root.readerError, keys].filter(String).join(" • ") || hint
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap

                    layer.effect: SoftShadow {}
                }
            }

            Row {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.margins: 36 * root.zoom
                spacing: 24 * root.zoom

                IconButton {
                    picture: "icons/keyboard.svg"
                    showLabel: true
                    size: 44 * root.zoom
                    text: root.words("Button to show/hide virtual keyboard", "Virtual Keyboard")
                    visible: Keyboards.KWinVirtualKeyboard.available

                    onClicked: {
                        if (Keyboards.KWinVirtualKeyboard.visible) {
                            Keyboards.KWinVirtualKeyboard.active = false;
                        } else {
                            password.forceActiveFocus(); // the on-screen keys go where the cursor is
                            Keyboards.KWinVirtualKeyboard.forceActivate();
                        }
                    }
                }

                IconButton {
                    picture: "icons/keyboard.svg"
                    showLabel: true
                    size: 44 * root.zoom
                    text: layouts.layoutNames.longName
                    visible: layouts.hasMultipleKeyboardLayouts
                    width: Math.max(implicitWidth, 90 * root.zoom) // stays in place when the name changes

                    onClicked: {
                        layouts.keyboardLayout.switchToNextLayout();
                        password.forceActiveFocus();
                    }

                    Workspace.KeyboardLayoutSwitcher {
                        id: layouts

                        acceptedButtons: Qt.NoButton
                        anchors.fill: parent
                    }
                }

                Breeze.Battery {
                    height: 44 * root.zoom
                }
            }

            Loader {
                active: config.showMediaControls
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 36 * root.zoom
                anchors.horizontalCenter: parent.horizontalCenter
                source: root.kde + "MediaControls.qml"
                width: 340 * root.zoom
            }

            Row {
                anchors.bottom: parent.bottom
                anchors.margins: 36 * root.zoom
                anchors.right: parent.right
                spacing: 24 * root.zoom

                IconButton {
                    picture: "icons/sleep.svg"
                    showLabel: true
                    size: 44 * root.zoom
                    text: root.words("@action:button", "Slee&p")
                    visible: session.canSuspend

                    onClicked: session.suspend()
                }

                IconButton {
                    picture: "icons/hibernate.svg"
                    showLabel: true
                    size: 44 * root.zoom
                    text: root.words("@action:button", "&Hibernate")
                    visible: session.canHibernate

                    onClicked: session.hibernate()
                }

                IconButton {
                    picture: "icons/users.svg"
                    showLabel: true
                    size: 44 * root.zoom
                    text: root.words("@action:button", "Switch &User")
                    visible: session.canSwitchUser

                    onClicked: session.switchUser()
                }
            }
        }

        // The volume and brightness display; KScreenLocker finds it by its name.
        Loader {
            active: root.viewVisible
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 120 * root.zoom
            anchors.horizontalCenter: parent.horizontalCenter
            source: root.kde + "LockOsd.qml"
            z: 2
        }
    }
}
