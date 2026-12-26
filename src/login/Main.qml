pragma ComponentBehavior: Bound

import QtQuick

// The login screen. SDDM provides sddm, userModel, sessionModel, keyboard and config.
Rectangle {
    id: root

    property bool busy: false
    property bool leaving: false
    property var people: []
    property int personIndex: Math.max(0, userModel.lastIndex)
    property int sessionIndex: Math.max(0, sessionModel.lastIndex)
    property var sessions: []
    property bool typesName: false

    readonly property bool asksName: typesName || people.length === 0
    // A picture of your own may be bright, so it is darkened a little. The theme's is dark enough.
    readonly property real dim: String(wallpaper.source) === "background.jpg" ? 0 : 0.3
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
    readonly property var person: people[Math.min(personIndex, people.length - 1)] ?? null
    readonly property var region: Qt.locale(config.locale || "")
    readonly property real zoom: Math.max(0.8, Math.min(2, height / 1200))

    function focusEntry() {
        (asksName && nameField.text === "" ? nameField : password).forceActiveFocus();
    }

    function chooseUser() {
        const above = asksName ? nameField : nameRow;
        notice.text = "";
        userMenu.popup(form, (form.width - userMenu.width) / 2, above.y + above.height + 6 * zoom);
    }

    function login() {
        const name = asksName ? nameField.text.trim() : person.name;
        if (busy || name === "") {
            return;
        }
        notice.text = "";
        busy = true;
        sddm.login(name, password.text, sessionIndex);
    }

    color: "#07080C"
    height: 1200
    width: 1920

    Component.onCompleted: focusEntry()

    Connections {
        function onInformationMessage(message: string) {
            notice.text = message;
        }

        function onLoginFailed() {
            root.busy = false;
            password.clear();
            notice.text = qsTr("Wrong password. Try again.");
            shake.restart();
            root.focusEntry();
        }

        function onLoginSucceeded() {
            root.leaving = true;
        }

        target: sddm
    }

    // Never stay locked if the login service does not answer.
    Timer {
        interval: 60000
        running: root.busy && !root.leaving

        onTriggered: root.busy = false
    }

    Instantiator {
        model: userModel

        delegate: QtObject {
            required property string icon
            required property string name
            required property string realName
        }

        onObjectAdded: (index, object) => root.people = root.people.concat([object])
    }

    Instantiator {
        model: sessionModel

        delegate: QtObject {
            required property string name
        }

        onObjectAdded: (index, object) => root.sessions = root.sessions.concat([object.name])
    }

    // In a loader, because the keyboard may not be installed.
    Loader {
        source: "KeyboardGuard.qml"
    }

    Image {
        id: wallpaper

        anchors.fill: parent
        Accessible.ignored: true
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        opacity: 0
        source: config.background || "background.jpg"
        sourceSize: Qt.size(root.width * Screen.devicePixelRatio, root.height * Screen.devicePixelRatio)

        onStatusChanged: {
            if (status === Image.Error && source !== Qt.resolvedUrl("background.jpg")) {
                source = "background.jpg";
            }
        }

        OpacityAnimator on opacity {
            duration: 350
            easing.type: Easing.OutCubic
            from: 0
            running: wallpaper.status === Image.Ready
            to: 1
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#07080C"
        opacity: root.dim
        visible: root.dim > 0
    }

    Item {
        id: content

        anchors.fill: parent
        opacity: root.leaving ? 0 : 1

        Behavior on opacity {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: parent.height * 0.1
            layer.enabled: !root.software
            spacing: 2 * root.zoom

            layer.effect: SoftShadow {}

            Text {
                id: clock

                property date now: new Date()

                anchors.horizontalCenter: parent.horizontalCenter
                color: "#FFFFFF"
                font.pixelSize: 88 * root.zoom
                font.weight: Font.Light
                renderType: Text.CurveRendering
                text: root.region.toString(now, root.region.timeFormat(Locale.ShortFormat)).replace(/\s*[AaPp]\.?[Mm]\.?$/, "")
                textFormat: Text.PlainText

                Timer {
                    interval: 1000
                    repeat: true
                    running: true

                    onTriggered: clock.now = new Date()
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                color: "@color.text@"
                font.pixelSize: 18 * root.zoom
                renderType: Text.CurveRendering
                text: root.region.toString(clock.now, root.region.dateFormat(Locale.LongFormat))
                textFormat: Text.PlainText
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
                name: root.asksName ? (nameField.text || "?") : (root.person.realName || root.person.name)
                // SDDM's stand-in picture is a plain grey figure; the letter looks better.
                picture: root.asksName || root.person.icon.endsWith("/sddm/faces/.face.icon") ? "" : root.person.icon
                width: height
            }

            Item {
                id: nameRow

                anchors.horizontalCenter: parent.horizontalCenter
                height: 30 * root.zoom
                visible: !root.asksName
                width: parent.width

                Text {
                    id: realName

                    anchors.centerIn: parent
                    color: "#FFFFFF"
                    elide: Text.ElideRight
                    font.pixelSize: 21 * root.zoom
                    font.weight: Font.Medium
                    layer.enabled: !root.software
                    renderType: Text.CurveRendering
                    text: root.person ? root.person.realName || root.person.name : ""
                    textFormat: Text.PlainText
                    width: Math.min(implicitWidth, parent.width - 72 * root.zoom)

                    layer.effect: SoftShadow {}
                }

                IconButton {
                    anchors.left: realName.right
                    anchors.leftMargin: 6 * root.zoom
                    anchors.verticalCenter: parent.verticalCenter
                    fill: "transparent"
                    picture: "icons/down.svg"
                    size: 30 * root.zoom
                    text: qsTr("Choose another user")

                    onClicked: root.chooseUser()
                }

                TapHandler {
                    enabled: !root.busy

                    onTapped: root.chooseUser()
                }
            }

            EntryField {
                id: nameField

                backdrop: wallpaper
                placeholderText: qsTr("User name")
                readOnly: root.busy
                rightPadding: 46 * root.zoom
                shade: root.dim
                visible: root.asksName
                width: parent.width
                zoom: root.zoom

                onAccepted: password.forceActiveFocus()

                IconButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 6 * root.zoom
                    anchors.verticalCenter: parent.verticalCenter
                    fill: "transparent"
                    picture: "icons/down.svg"
                    size: 34 * root.zoom
                    text: qsTr("Choose another user")
                    visible: root.people.length > 0

                    onClicked: root.chooseUser()
                }
            }

            EntryField {
                id: password

                // SDDM does not report Caps Lock on every system, so the typed letters tell as well.
                property bool capsKnown: false
                property bool capsOn: false
                property bool shown: false

                backdrop: wallpaper
                echoMode: shown ? TextInput.Normal : TextInput.Password
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                passwordCharacter: "●"
                placeholderText: qsTr("Password")
                readOnly: root.busy
                rightPadding: 86 * root.zoom
                shade: root.dim
                width: parent.width
                zoom: root.zoom

                Keys.onPressed: event => {
                    const lower = event.text.toLowerCase();
                    if (event.key === Qt.Key_CapsLock) {
                        capsOn = capsKnown && !capsOn;
                    } else if (event.key === Qt.Key_Escape) {
                        clear();
                    } else if (event.text.length === 1 && lower !== event.text.toUpperCase()) {
                        capsKnown = true;
                        capsOn = (event.text !== lower) !== Boolean(event.modifiers & Qt.ShiftModifier);
                    }
                }
                onAccepted: root.login()
                onTextEdited: notice.text = ""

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
                    enabled: !root.busy
                    fill: "@color.accentFill@"
                    picture: "icons/arrow.svg"
                    size: 36 * root.zoom
                    text: qsTr("Log in")

                    onClicked: root.login()
                }
            }

            // Its height never changes, so nothing jumps when a message appears.
            Text {
                id: notice

                Accessible.name: shownText
                Accessible.role: Accessible.AlertMessage

                readonly property string shownText: text || (root.busy ? "" : keyboard.capsLock || password.capsOn ? qsTr("Caps Lock is on") : "")

                color: "transparent"
                font.pixelSize: 14 * root.zoom
                height: 40 * root.zoom
                textFormat: Text.PlainText
                width: parent.width

                Text {
                    anchors.fill: parent
                    Accessible.ignored: true
                    color: notice.text ? "@color.text@" : "@color.neutral@"
                    font: notice.font
                    horizontalAlignment: Text.AlignHCenter
                    layer.enabled: !root.software
                    renderType: Text.CurveRendering
                    text: notice.shownText
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap

                    layer.effect: SoftShadow {}
                }
            }
        }

        IconButton {
            id: sessionButton

            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.margins: 36 * root.zoom
            picture: "icons/down.svg"
            showLabel: true
            size: 44 * root.zoom
            text: root.sessions[root.sessionIndex] ?? ""
            visible: root.sessions.length > 1

            onClicked: sessionMenu.popup(sessionButton, 0, -sessionMenu.fullHeight - 8 * root.zoom)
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
                text: qsTr("Sleep")
                visible: sddm.canSuspend

                onClicked: sddm.suspend()
            }

            IconButton {
                picture: "icons/restart.svg"
                showLabel: true
                size: 44 * root.zoom
                text: qsTr("Restart")
                visible: sddm.canReboot

                onClicked: sddm.reboot()
            }

            IconButton {
                picture: "icons/shutdown.svg"
                showLabel: true
                size: 44 * root.zoom
                text: qsTr("Shut Down")
                visible: sddm.canPowerOff

                onClicked: sddm.powerOff()
            }
        }
    }

    ChoiceMenu {
        id: userMenu

        current: root.asksName ? names.length - 1 : root.personIndex
        names: root.people.map(person => person.realName || person.name).concat([qsTr("Someone else…")])
        zoom: root.zoom

        onChosen: index => {
            root.typesName = index === root.people.length;
            if (!root.typesName) {
                root.personIndex = index;
            }
            password.clear();
        }
        onClosed: root.focusEntry()
    }

    ChoiceMenu {
        id: sessionMenu

        current: root.sessionIndex
        names: root.sessions
        zoom: root.zoom

        onChosen: index => root.sessionIndex = index
        onClosed: root.focusEntry()
    }
}
