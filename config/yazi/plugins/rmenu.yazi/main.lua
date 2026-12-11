--- @sync entry

-- rmenu.yazi — клавиатурная часть ПКМ-меню.
-- Само меню рисуется в init.lua (RMenu), плагин только переключает пункты
-- и выполняет выбранный. Если меню закрыто — повторяет дефолтное действие.

local M = {}

local function default_action(cmd)
    if cmd == "up" then
        ya.emit("arrow", { "prev" })
    elseif cmd == "down" then
        ya.emit("arrow", { "next" })
    elseif cmd == "enter" then
        ya.emit("plugin", { "smart-enter" })
    elseif cmd == "quit" then
        ya.emit("quit", {})
    elseif cmd == "quit_no_cwd" then
        ya.emit("quit", { no_cwd_file = true })
    elseif cmd == "close_tab" then
        ya.emit("close", {})
    elseif cmd == "suspend" then
        ya.emit("suspend", {})
    else
        ya.emit("escape", {})
    end
end

function M:entry(job)
    local cmd = job and job.args and job.args[1] or "close"

    if RMenu and RMenu.open then
        if cmd == "up" then
            RMenu:move(-1)
            return
        elseif cmd == "down" then
            RMenu:move(1)
            return
        elseif cmd == "enter" then
            RMenu:activate()
            return
        end

        -- Сначала выключаем hover-режим, потом выходим/закрываем вкладку.
        RMenu:close()

        if cmd == "quit" or cmd == "quit_no_cwd" or cmd == "close_tab" or cmd == "suspend" then
            default_action(cmd)
        end
        return
    end

    default_action(cmd)
end

return M
