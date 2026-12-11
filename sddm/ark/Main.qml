import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    anchors.fill: parent

    // ---------------------------------------------------------------- палитры
    property int palIndex: 0

    readonly property var palettes: [
        {
            name: "Dracula",
            bg: "#282a36",
            card: "#d9282a36",
            surface: "#44475a",
            fg: "#f8f8f2",
            accent: "#bd93f9",
            muted: "#6272a4",
            border: "#6272a4",
            error: "#ff5555",
            icon: "\udb81\udd22"
        },
        {
            name: "Tokyo Night",
            bg: "#1a1b26",
            card: "#d91a1b26",
            surface: "#292e42",
            fg: "#c0caf5",
            accent: "#7aa2f7",
            muted: "#565f89",
            border: "#414868",
            error: "#f7768e",
            icon: "\udb82\ude1a"
        }
    ]

    readonly property var pal: palettes[palIndex]

    color: pal.bg

    // ------------------------------------------------------------- фон/обои
    Image {
        anchors.fill: parent
        source: "background.png"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.28)
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * 0.35
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.55) }
        }
    }

    // ------------------------------------------------------- кнопки питания
    readonly property var powerActions: [
        { icon: "\uf011", label: "Выключить", action: "power" },
        { icon: "\uf021", label: "Перезагрузка", action: "reboot" },
        { icon: "\uf186", label: "Спящий режим", action: "suspend" }
    ]

    function doLogin() {
        if (userField.text.length === 0) {
            userField.forceActiveFocus()
            return
        }
        errorText.text = ""
        sddm.login(userField.text, passField.text,
                   Math.max(0, sessionModel.lastIndex))
    }

    function doPower(action) {
        if (action === "power")
            sddm.powerOff()
        else if (action === "reboot")
            sddm.reboot()
        else if (action === "suspend")
            sddm.suspend()
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            errorText.text = "Неверный логин или пароль"
            passField.text = ""
            passField.forceActiveFocus()
        }

        function onLoginSucceeded() {
            errorText.text = ""
        }

        function onInformationMessage(message) {
            errorText.text = message
        }
    }

    // ------------------------------------------------------------- карточка
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(400, parent.width * 0.9)
        height: column.implicitHeight + 48
        radius: 20
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.10)

        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: 24
            spacing: 12

            Text {
                Layout.fillWidth: true
                text: "Вход"
                color: pal.fg
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 22
                font.bold: true
            }

            // -------------------------------------------------- имя пользователя
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 10
                color: pal.surface
                border.width: 1
                border.color: userField.activeFocus
                    ? pal.accent
                    : Qt.rgba(1, 1, 1, 0.06)

                TextInput {
                    id: userField
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: pal.fg
                    selectionColor: pal.accent
                    selectedTextColor: pal.bg
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 15
                    clip: true
                    onAccepted: passField.forceActiveFocus()

                    Text {
                        visible: userField.text.length === 0
                        text: "Имя пользователя"
                        color: pal.muted
                        font: userField.font
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // ---------------------------------------------------------- пароль
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 10
                color: pal.surface
                border.width: 1
                border.color: passField.activeFocus
                    ? pal.accent
                    : Qt.rgba(1, 1, 1, 0.06)

                TextInput {
                    id: passField
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: pal.fg
                    selectionColor: pal.accent
                    selectedTextColor: pal.bg
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 15
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    clip: true
                    onAccepted: root.doLogin()
                }

                Text {
                    visible: passField.text.length === 0
                    text: "Пароль"
                    color: pal.muted
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 15
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // ------------------------------------------------------ кнопка входа
            Rectangle {
                id: loginButton
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                radius: 10
                color: loginMouse.containsMouse
                    ? Qt.lighter(pal.accent, 1.08)
                    : pal.accent
                scale: loginMouse.containsMouse ? 1.03 : 1.0

                Behavior on scale {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                Text {
                    anchors.centerIn: parent
                    text: "\udb80\udf42  Войти"
                    color: pal.bg
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 16
                    font.bold: true
                }

                MouseArea {
                    id: loginMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.doLogin()
                }
            }

            // ------------------------------------------------- кнопки питания
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 10

                Repeater {
                    model: root.powerActions

                    delegate: Rectangle {
                        id: powerButton
                        required property var modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: 68
                        radius: 10
                        color: powerMouse.containsMouse
                            ? Qt.rgba(1, 1, 1, 0.10)
                            : Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.06)
                        scale: powerMouse.containsMouse ? 1.06 : 1.0

                        Behavior on scale {
                            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 3

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: powerButton.modelData.icon
                                color: pal.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 20
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: powerButton.modelData.label
                                color: pal.fg
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }
                        }

                        MouseArea {
                            id: powerMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.doPower(powerButton.modelData.action)
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------ сообщение об ошибке
    // вынесено из layout, чтобы не менять отступы между полями и кнопкой
    Rectangle {
        id: errorPill
        anchors.horizontalCenter: card.horizontalCenter
        anchors.bottom: card.top
        anchors.bottomMargin: 10
        width: errorText.implicitWidth + 28
        height: 30
        radius: 8
        color: Qt.rgba(0, 0, 0, 0.60)
        border.width: 1
        border.color: pal.error
        visible: errorText.text !== ""

        Text {
            id: errorText
            anchors.centerIn: parent
            text: ""
            color: pal.error
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 12
        }
    }

    // -------------------------------------------- переключатель темы (слева)
    Rectangle {
        id: themeToggle
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 28
        width: 46
        height: 46
        radius: 12
        color: themeMouse.containsMouse
            ? Qt.rgba(1, 1, 1, 0.16)
            : Qt.rgba(0, 0, 0, 0.38)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.15)
        scale: themeMouse.containsMouse ? 1.10 : 1.0

        Behavior on scale {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        Text {
            anchors.centerIn: parent
            text: root.pal.icon
            color: root.pal.fg
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 20
        }

        MouseArea {
            id: themeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.palIndex = (root.palIndex + 1) % root.palettes.length
        }
    }

    Text {
        anchors.left: parent.left
        anchors.bottom: themeToggle.top
        anchors.leftMargin: 28
        anchors.bottomMargin: 6
        text: root.pal.name
        visible: themeMouse.containsMouse
        color: root.pal.fg
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 11
        opacity: 0.8
    }

    Component.onCompleted: {
        if (userModel.lastUser) {
            userField.text = userModel.lastUser
            passField.forceActiveFocus()
        } else {
            userField.forceActiveFocus()
        }
    }
}
