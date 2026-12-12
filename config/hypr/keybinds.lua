-- =====================================================================
--  КЛАВИШИ HYPRLAND
--  Формат:  bind("клавиши", действие, "Раздел: Описание")
--  Описание автоматически попадает в окно справки (SUPER+A).
--  Необязательно: "Раздел: Описание | Как показать клавиши"
--  Клавиша без описания в справке не появится.
-- =====================================================================
local mainMod     = "SUPER"
local terminal    = "kitty"
local fileManager = "kitty -e yazi"
local editor      = "zeditor"
local browser     = "firefox"

local function bind(keys, dispatcher, description, flags)
    flags = flags or {}
    if description then flags.description = description end
    if next(flags) then
        hl.bind(keys, dispatcher, flags)
    else
        hl.bind(keys, dispatcher)
    end
end

-- Система
bind(mainMod .. " + escape", hl.dsp.exec_cmd("hyprctl dispatch 'hl.dsp.exit()'"), "Система: Выйти из сессии")
bind("PRINT", hl.dsp.exec_cmd("screenshot full"), "Система: Скриншот — весь экран")

-- Приложения
bind(mainMod .. " + Q", hl.dsp.exec_cmd(terminal),    "Приложения: Терминал")
bind(mainMod .. " + B", hl.dsp.exec_cmd(browser),     "Приложения: Браузер")
bind(mainMod .. " + Y", hl.dsp.exec_cmd("qs ipc call ui youtube"), "Приложения: YouTube-плеер")
bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager), "Приложения: Файловый менеджер")
bind(mainMod .. " + Z", hl.dsp.exec_cmd(editor),      "Приложения: Редактор")

-- Меню панели (Quickshell)
bind(mainMod .. " + R",  hl.dsp.exec_cmd("qs ipc call ui launcher"),   "Меню панели: Меню приложений")
bind(mainMod .. " + W",  hl.dsp.exec_cmd("qs ipc call ui wallpapers"), "Меню панели: Настройки — обои")
bind(mainMod .. " + T",  hl.dsp.exec_cmd("qs ipc call ui themes"),     "Меню панели: Настройки — темы")
bind(mainMod .. " + A", hl.dsp.exec_cmd("qs ipc call ui shortcuts"),   "Меню панели: Эта справка")
bind(mainMod .. " + S", hl.dsp.exec_cmd("qs ipc call ui settings"), "Меню панели: Настройки")

-- Окна
bind(mainMod .. " + C", hl.dsp.window.close(),                        "Окна: Закрыть окно")
bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }),   "Окна: Плавающее / обычное")
bind(mainMod .. " + P", hl.dsp.window.pseudo(),                       "Окна: Pseudo-режим")
bind(mainMod .. " + J", hl.dsp.layout("togglesplit"),                 "Окна: Сменить направление разделения")
bind(mainMod .. " + M", hl.dsp.workspace.toggle_special("minimized"), "Окна: Свёрнутые окна")

-- Фокус стрелками (в справке одной строкой)
bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }),  "Окна: Переключить фокус | Super + ← ↑ ↓ →")
bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Рабочие столы 1-10 (в справке по одной строке на всю группу)
for i = 1, 10 do
    local key = i % 10 -- 10 -> клавиша 0
    bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }),
         i == 1 and "Рабочие столы: Перейти на стол | Super + 1…0" or nil)
    bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }),
         i == 1 and "Рабочие столы: Перенести окно на стол | Super + Shift + 1…0" or nil)
end

bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), "Рабочие столы: Листать столы | Super + Колесо мыши")
bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
bind("ALT + Tab", hl.dsp.focus({ workspace = "previous" }), "Рабочие столы: Предыдущий стол")

-- Мышь
bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   "Окна: Перетащить окно",     { mouse = true })
bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), "Окна: Изменить размер окна", { mouse = true })

-- Мультимедиа-клавиши (в справке одной строкой)
bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), "Система: Звук, плеер | Fn", { locked = true, repeating = true })
bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      nil, { locked = true, repeating = true })
bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     nil, { locked = true, repeating = true })
bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   nil, { locked = true, repeating = true })
bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       nil, { locked = true })
bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), nil, { locked = true })
bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), nil, { locked = true })
bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   nil, { locked = true })
