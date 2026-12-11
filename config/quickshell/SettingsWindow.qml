import QtQuick
import Quickshell

// Настройки: Темы и Обои. Обычное окно, не layer-shell.
// Открывается по Super+T / Super+W / Super+S или шестерёнкой в баре.
FloatingWindow {
    id: win

    visible: UiState.panel === "settings"
    title: "Settings"
    implicitWidth: 900
    implicitHeight: 620
    color: "transparent"

    // На NixOS страница «Пакеты» не работает: она управляет pacman, а пакеты
    // здесь декларативные (configuration.nix). Поэтому оставлены только темы и
    // обои; PackagesPage.qml остаётся в репозитории для Arch-ветки.
    readonly property var pages: [
        { id: "themes", name: "Themes", icon: "\uf1fc", source: "ThemesPage.qml" },
        { id: "wallpapers", name: "Wallpapers", icon: "\uf03e", source: "WallpapersPage.qml" }
    ]

    property int currentPage: 0

    function showPage(index) {
        currentPage = index
        UiState.panel = "settings"
    }

    // Super+T / Super+W переключают страницу; Super+S открывает/закрывает окно.
    function togglePage(index) {
        if (UiState.panel === "settings" && currentPage === index) {
            UiState.panel = ""
            return
        }
        showPage(index)
    }

    onVisibleChanged: if (visible) Qt.callLater(() => panel.forceActiveFocus())

    function close() {
        UiState.panel = ""
    }

    Rectangle {
        id: panel
        anchors.fill: parent
        color: Qt.alpha(Theme.bg, 0.92)
        border.color: Theme.accent
        border.width: 1
        focus: true

        Keys.onEscapePressed: win.close()

        MouseArea {
            anchors.fill: parent
        }

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            Text {
                width: parent.width - 28
                text: "Settings"
                color: Theme.fg
                font.pixelSize: 20
                font.bold: true
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.border
            }

            Row {
                width: parent.width
                height: parent.height - 70
                spacing: 12

                Rectangle {
                    width: 190
                    height: parent.height
                    radius: 12
                    color: Qt.alpha(Theme.surface, 0.6)

                    Column {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4

                        Repeater {
                            model: win.pages

                            Rectangle {
                                required property var modelData
                                required property int index

                                width: parent.width
                                height: 38
                                radius: 9
                                color: win.currentPage === index ? Qt.alpha(Theme.accent, 0.22) : "transparent"
                                border.color: win.currentPage === index ? Theme.accent : "transparent"
                                border.width: 1

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.icon
                                    color: win.currentPage === index ? Theme.accent : Theme.muted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 32
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.name
                                    color: win.currentPage === index ? Theme.fg : Theme.muted
                                    font.pixelSize: 14
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.currentPage = index
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width - 202
                    height: parent.height
                    radius: 12
                    color: Qt.alpha(Theme.bg, 0.6)
                    border.color: Theme.border
                    border.width: 1

                    Loader {
                        anchors.fill: parent
                        source: win.pages[win.currentPage].source
                    }
                }
            }
        }
    }

    Text {
        id: closeButton
        anchors.top: panel.top
        anchors.right: panel.right
        anchors.margins: 14
        text: "✕"
        color: closeMouse.containsMouse ? Theme.error : Theme.muted
        font.pixelSize: 16
        z: 2

        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: win.close()
        }
    }
}
