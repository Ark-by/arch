import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Пакеты: явно установленные (pacman -Qe) — имя, версия, репозиторий,
// размер и дата установки. Поиск, обновление, удаление через kitty+sudo.
Item {
    id: page

    property var items: []
    property var visibleItems: []
    property string query: ""
    property string status: ""
    property bool loading: false
    property string pendingDelete: ""
    property bool sortDesc: true

    function dateTs(s) {
        const m = /^(\w{3}) (\d{1,2}) (\w{3}) (\d{4}) (\d{1,2}):(\d{2}):(\d{2}) (AM|PM)/.exec(s)
        if (!m)
            return 0

        const months = {
            Jan: 0, Feb: 1, Mar: 2, Apr: 3, May: 4, Jun: 5,
            Jul: 6, Aug: 7, Sep: 8, Oct: 9, Nov: 10, Dec: 11
        }
        const mon = months[m[3]] !== undefined ? months[m[3]] : 0

        let h = parseInt(m[5], 10)
        if (m[8] === "PM" && h < 12)
            h += 12
        if (m[8] === "AM" && h === 12)
            h = 0

        return new Date(
            parseInt(m[4], 10),
            mon,
            parseInt(m[2], 10),
            h,
            parseInt(m[6], 10),
            parseInt(m[7], 10)
        ).getTime()
    }

    function applyFilter() {
        const q = page.query.trim().toLowerCase()
        let out

        if (q === "") {
            out = page.items.slice()
        } else {
            out = []
            for (const it of page.items) {
                if (it.name.toLowerCase().includes(q) || it.repo.toLowerCase().includes(q))
                    out.push(it)
            }
        }

        out.sort((a, b) => page.sortDesc ? b.ts - a.ts : a.ts - b.ts)
        page.visibleItems = out
    }

    function parse(text) {
        const out = []
        const lines = ("" + text).split("\n")

        for (const line of lines) {
            if (line === "")
                continue

            const p = line.split("\t")
            if (p.length >= 5) {
                out.push({
                    name: p[0],
                    version: p[1],
                    repo: p[2] === "local" ? "AUR" : p[2],
                    size: p[3],
                    date: p[4],
                    ts: page.dateTs(p[4])
                })
            }
        }

        page.items = out
        page.applyFilter()
        page.status = out.length + " пакетов"
    }

    function refresh() {
        page.loading = true
        lister.running = true
    }

    function askDelete(name) {
        if (page.pendingDelete === name) {
            page.pendingDelete = ""
            page.status = "Удаление: " + name
            Quickshell.execDetached(["kitty", "--hold", "-e", "sudo", "pacman", "-Rns", name])
            refreshTimer.restart()
        } else {
            page.pendingDelete = name
            page.status = "Нажми × ещё раз — удалить " + name
            resetTimer.restart()
        }
    }

    Component.onCompleted: refresh()

    Process {
        id: lister
        command: ["bash", "-c",
            "LC_ALL=C pacman -Qei | awk -F': ' '" +
            "/^Name/ { n=$2; v=\"\"; r=\"local\"; s=\"\"; d=\"\" } " +
            "/^Version/ { v=$2 } " +
            "/^Repository/ { r=$2 } " +
            "/^Installed Size/ { s=$2 } " +
            "/^Install Date/ { d=$2; print n \"\\t\" v \"\\t\" r \"\\t\" s \"\\t\" d }'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                page.loading = false
                page.parse(this.text)
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const t = ("" + this.text).trim()
                if (t !== "") {
                    page.loading = false
                    page.status = "Ошибка: " + t
                }
            }
        }
    }

    Timer {
        id: resetTimer
        interval: 3000
        onTriggered: {
            page.pendingDelete = ""
            page.status = ""
        }
    }

    Timer {
        id: refreshTimer
        interval: 5000
        onTriggered: page.refresh()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Packages"
                color: Theme.accent
                font.pixelSize: 18
                font.bold: true
            }

            Text {
                Layout.fillWidth: true
                text: page.status
                color: Theme.muted
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Rectangle {
                width: 92
                height: 30
                radius: 8
                color: sortMouse.containsMouse ? Qt.alpha(Theme.accent, 0.25) : Qt.alpha(Theme.surface, 0.5)
                border.color: Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: page.sortDesc ? "Дата ↓" : "Дата ↑"
                    color: Theme.fg
                    font.pixelSize: 11
                }

                MouseArea {
                    id: sortMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        page.sortDesc = !page.sortDesc
                        page.applyFilter()
                    }
                }
            }

            Rectangle {
                width: 104
                height: 30
                radius: 8
                color: refreshMouse.containsMouse ? Qt.darker(Theme.accent, 1.15) : Theme.accent

                Text {
                    anchors.centerIn: parent
                    text: page.loading ? "…" : "Обновить"
                    color: Theme.bg
                    font.pixelSize: 12
                    font.bold: true
                }

                MouseArea {
                    id: refreshMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.refresh()
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 36
            radius: 8
            color: Qt.alpha(Theme.surface, 0.5)
            border.color: queryInput.activeFocus ? Theme.accent : Theme.border
            border.width: 1

            TextInput {
                id: queryInput
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fg
                font.pixelSize: 13
                selectByMouse: true
                clip: true
                onTextChanged: {
                    page.query = text
                    page.applyFilter()
                }

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: "Поиск по имени или репозиторию…"
                    color: Theme.muted
                    font.pixelSize: 13
                    visible: queryInput.text === ""
                }
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: page.visibleItems
            spacing: 4

            delegate: Rectangle {
                required property var modelData

                width: ListView.view.width
                height: 44
                radius: 8
                color: page.pendingDelete === modelData.name
                    ? Qt.alpha(Theme.error, 0.2)
                    : Qt.alpha(Theme.surface, 0.35)
                border.color: page.pendingDelete === modelData.name ? Theme.error : Theme.border
                border.width: 1

                Text {
                    x: 10
                    width: 180
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name
                    color: Theme.fg
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }
                Text {
                    x: 195
                    width: 110
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.version
                    color: Theme.muted
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
                Text {
                    x: 310
                    width: 90
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.repo
                    color: modelData.repo === "AUR" ? Theme.warning : Theme.accent
                    font.pixelSize: 11
                }
                Text {
                    x: 405
                    width: 80
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.size
                    color: Theme.muted
                    font.pixelSize: 11
                }
                Text {
                    x: 490
                    width: 100
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.date
                    color: Theme.muted
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    radius: 6
                    color: delMouse.containsMouse ? Qt.alpha(Theme.error, 0.85) : Qt.alpha(Theme.bg, 0.6)
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: delMouse.containsMouse ? Theme.bg : Theme.fg
                        font.pixelSize: 15
                    }

                    MouseArea {
                        id: delMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: page.askDelete(modelData.name)
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: page.visibleItems.length === 0 && !page.loading
            text: page.query === "" ? "Пакетов нет" : "Ничего не найдено"
            color: Theme.muted
            font.pixelSize: 11
        }
    }
}
