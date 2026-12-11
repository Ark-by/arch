import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Пакеты: явно установленные (pacman -Qe).
// Репозиторий определяется через pacman -Qmq (AUR) и pacman -Si (repo).
// Удаление — только после dry-run и подтверждения; критичные пакеты защищены.
//
// ARCH-ONLY: на NixOS страница не подключена (SettingsWindow.qml), пакеты
// декларативные. Файл оставлен для ветки links.
Item {
    id: page

    readonly property string home: Quickshell.env("HOME")
    readonly property string listScript: home + "/.config/quickshell/scripts/packages-list.sh"

    // Эти пакеты нельзя удалять из UI: система/GPU/вход/базовая оболочка.
    readonly property var protectedPackages: ({
        "base": true,
        "base-devel": true,
        "linux": true,
        "linux-firmware": true,
        "amd-ucode": true,
        "nvidia-utils": true,
        "nvidia-open": true,
        "mesa": true,
        "systemd": true,
        "pacman": true,
        "sudo": true,
        "hyprland": true,
        "greetd": true,
        "hyprlogin": true,
        "quickshell": true,
        "kitty": true,
        "fish": true
    })

    property var items: []
    property var visibleItems: []
    property string query: ""
    property string status: ""
    property bool loading: false
    property bool sortDesc: true

    property bool deleting: false
    property string confirmName: ""
    property var confirmList: []
    property bool confirmLoading: false
    property string confirmError: ""
    property string deleteError: ""
    property string dryRunFor: ""

    function dateTs(s) {
        // Sat Nov 28 12:42:48 2026
        const m = /^(\w{3}) (\w{3}) (\d{1,2}) (\d{2}):(\d{2}):(\d{2}) (\d{4})/.exec(s)
        if (!m)
            return 0

        const months = {
            Jan: 0, Feb: 1, Mar: 2, Apr: 3, May: 4, Jun: 5,
            Jul: 6, Aug: 7, Sep: 8, Oct: 9, Nov: 10, Dec: 11
        }
        const mon = months[m[2]] !== undefined ? months[m[2]] : 0

        return new Date(
            parseInt(m[7], 10),
            mon,
            parseInt(m[3], 10),
            parseInt(m[4], 10),
            parseInt(m[5], 10),
            parseInt(m[6], 10)
        ).getTime()
    }

    function findItem(name) {
        for (const it of page.items) {
            if (it.name === name)
                return it
        }
        return null
    }

    function isProtected(name) {
        return page.protectedPackages[name] === true
    }

    function isRequired(item) {
        return item.requiredBy !== "" && item.requiredBy !== "None"
    }

    function canDelete(item) {
        return !page.isProtected(item.name) && !page.isRequired(item)
    }

    function applyFilter() {
        const q = page.query.trim().toLowerCase()
        let out

        if (q === "") {
            out = page.items.slice()
        } else {
            out = []
            for (const it of page.items) {
                if (it.name.toLowerCase().includes(q)
                    || it.repo.toLowerCase().includes(q)
                    || ("" + it.description).toLowerCase().includes(q))
                    out.push(it)
            }
        }

        out.sort((a, b) => page.sortDesc ? b.ts - a.ts : a.ts - b.ts)
        page.visibleItems = out
    }

    function parse(text) {
        const out = []
        const foreign = ({})
        const repos = ({})
        let mode = "main"

        for (const line of ("" + text).split("\n")) {
            if (line === "")
                continue
            if (line === "@@FOREIGN@@") {
                mode = "foreign"
                continue
            }
            if (line === "@@REPOS@@") {
                mode = "repos"
                continue
            }

            const p = line.split("\t")

            if (mode === "main") {
                if (p.length >= 7) {
                    out.push({
                        name: p[0],
                        version: p[1],
                        date: p[2],
                        size: p[3],
                        requiredBy: p[4],
                        reason: p[5],
                        description: p[6],
                        repo: "repo",
                        ts: page.dateTs(p[2])
                    })
                }
            } else if (mode === "foreign") {
                foreign[line] = true
            } else if (mode === "repos" && p.length >= 2) {
                repos[p[0]] = p[1]
            }
        }

        for (const it of out) {
            it.repo = foreign[it.name] ? "AUR" : (repos[it.name] || "repo")
        }

        page.items = out
        page.applyFilter()
        page.status = out.length + " пакетов"
    }

    function refresh() {
        page.loading = true
        page.status = "Обновляю список…"
        lister.running = true
    }

    function closeConfirm() {
        if (page.deleting)
            return

        page.confirmName = ""
        page.confirmList = []
        page.confirmError = ""
        page.confirmLoading = false
    }

    function askDelete(name) {
        const item = page.findItem(name)
        if (!item)
            return

        if (page.isProtected(name)) {
            page.status = name + " защищён от удаления"
            return
        }
        if (page.isRequired(item)) {
            page.status = name + " нужен другим пакетам: " + item.requiredBy
            return
        }

        page.confirmName = name
        page.confirmList = []
        page.confirmError = ""
        page.deleteError = ""
        page.confirmLoading = true
        page.dryRunFor = name

        dryRun.command = [
            "bash", "-c",
            "LC_ALL=C pacman -Rs --print -- \"$1\"",
            "sh", name
        ]
        dryRun.running = true
    }

    function runDelete() {
        if (page.deleting || page.confirmName === "" || page.confirmList.length === 0)
            return

        page.deleting = true
        page.deleteError = ""
        page.status = "Удаление: " + page.confirmName

        // pkexec: пароль спрашивает polkit-агент, отдельный терминал не нужен.
        removeProc.command = [
            "/usr/bin/pkexec", "/usr/bin/pacman",
            "-Rns", "--noconfirm", page.confirmName
        ]
        removeProc.running = true
    }

    Component.onCompleted: refresh()

    Process {
        id: lister
        command: ["bash", page.listScript]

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

        onExited: {
            if (page.loading) {
                page.loading = false
                page.status = "Не удалось обновить список"
            }
        }
    }

    Process {
        id: dryRun
        command: ["true"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (page.confirmName !== page.dryRunFor)
                    return

                const t = ("" + this.text).trim()
                page.confirmList = t === "" ? [] : t.split("\n").filter(l => l !== "")
                page.confirmLoading = false
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                if (page.confirmName !== page.dryRunFor)
                    return

                page.confirmError = ("" + this.text).trim()
            }
        }

        onExited: {
            if (page.confirmName !== page.dryRunFor)
                return

            page.confirmLoading = false
            if (page.confirmList.length === 0 && page.confirmError === "")
                page.confirmError = "pacman не вернул список удаления"
        }
    }

    Process {
        id: removeProc
        command: ["true"]

        stderr: StdioCollector {
            onStreamFinished: {
                const t = ("" + this.text).trim()
                if (t !== "")
                    page.deleteError = t
            }
        }

        onExited: (code) => {
            page.deleting = false

            if (code !== 0) {
                if (page.deleteError === "")
                    page.deleteError = "pkexec/pacman завершился с кодом " + code
                page.status = "Ошибка удаления: " + page.confirmName
                return
            }

            page.confirmName = ""
            page.confirmList = []
            page.confirmError = ""
            page.deleteError = ""
            page.confirmLoading = false
            page.dryRunFor = ""
            page.refresh()
        }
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
                Layout.preferredWidth: 92
                Layout.preferredHeight: 30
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
                Layout.preferredWidth: 104
                Layout.preferredHeight: 30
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
            Layout.preferredHeight: 36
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
                    text: "Поиск по имени, репозиторию или описанию…"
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
                color: page.confirmName === modelData.name
                    ? Qt.alpha(Theme.error, 0.18)
                    : Qt.alpha(Theme.surface, 0.35)
                border.color: page.confirmName === modelData.name ? Theme.error : Theme.border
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
                    readonly property bool locked: page.isProtected(modelData.name)
                    readonly property bool required: page.isRequired(modelData)

                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 26
                    radius: 6
                    color: locked || required
                        ? Qt.alpha(Theme.surface, 0.6)
                        : (delMouse.containsMouse ? Qt.alpha(Theme.error, 0.85) : Qt.alpha(Theme.bg, 0.6))
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: parent.locked ? "lock" : (parent.required ? "used" : "×")
                        color: parent.locked
                            ? Theme.muted
                            : (parent.required ? Theme.warning : (delMouse.containsMouse ? Theme.bg : Theme.fg))
                        font.pixelSize: parent.locked || parent.required ? 9 : 15
                        font.bold: parent.locked || parent.required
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

    // Подтверждение удаления: показываем, что именно уберёт pacman -Rs.
    Rectangle {
        id: confirmOverlay
        anchors.fill: parent
        z: 50
        visible: page.confirmName !== ""
        color: "#99000000"

        MouseArea {
            anchors.fill: parent
            onClicked: page.closeConfirm()
        }

        Rectangle {
            width: Math.min(520, parent.width - 40)
            height: Math.min(380, parent.height - 40)
            anchors.centerIn: parent
            radius: 14
            color: Theme.bg
            border.color: Theme.error
            border.width: 1

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: "Удалить " + page.confirmName + "?"
                    color: Theme.fg
                    font.pixelSize: 16
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: page.deleting
                        ? "Удаляю… pkexec запросит пароль"
                        : (page.confirmLoading
                            ? "Считаю зависимости…"
                            : (page.deleteError !== ""
                                ? page.deleteError
                                : (page.confirmList.length > 0
                                    ? "Будет удалено " + page.confirmList.length + " пакетов:"
                                    : (page.confirmError !== ""
                                        ? page.confirmError
                                        : "Список удаления пуст"))))
                    color: (page.deleteError !== "" || page.confirmError !== "") ? Theme.error : Theme.muted
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: page.confirmList
                    spacing: 2

                    delegate: Text {
                        required property var modelData
                        width: ListView.view.width
                        text: "• " + modelData
                        color: Theme.fg
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: 100
                        Layout.preferredHeight: 32
                        radius: 8
                        color: cancelMouse.containsMouse ? Qt.alpha(Theme.surface, 0.9) : Qt.alpha(Theme.surface, 0.5)
                        border.color: Theme.border
                        border.width: 1
                        opacity: page.deleting ? 0.5 : 1

                        Text {
                            anchors.centerIn: parent
                            text: "Отмена"
                            color: Theme.fg
                            font.pixelSize: 12
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            enabled: !page.deleting
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.closeConfirm()
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 120
                        Layout.preferredHeight: 32
                        radius: 8
                        color: (page.confirmLoading || page.deleting || page.confirmList.length === 0)
                            ? Qt.alpha(Theme.error, 0.4)
                            : Theme.error
                        opacity: (page.confirmLoading || page.deleting || page.confirmList.length === 0) ? 0.6 : 1

                        Text {
                            anchors.centerIn: parent
                            text: page.deleting ? "Удаляю…" : "Удалить"
                            color: Theme.bg
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !page.confirmLoading && !page.deleting && page.confirmList.length > 0
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.runDelete()
                        }
                    }
                }
            }
        }
    }
}
