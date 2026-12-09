-- =========================================
-- Mouse settings
-- =========================================

local DOUBLE_CLICK_INTERVAL = 0.35
local last_left_click = nil

local function get_time()
    local t = ya.time()

    if type(t) == "number" then
        return t
    end

    return t.unix
end


-- =========================================
-- Small helpers
-- =========================================

local function style_with(style, mask)
    local s = ui.Style()

    if style then
        s = s:patch(style)
    end
    if mask then
        s = s:patch(mask)
    end

    return s
end

local function truncate_fit(text, width)
    width = math.max(0, width)
    text = ui.truncate(text, { max = width })

    local pad = width - ui.Line(text):width()
    if pad > 0 then
        text = text .. string.rep(" ", pad)
    end

    return text
end


-- =========================================
-- File list mouse actions
-- =========================================

function Entity:click(event, up)
    if event.is_middle then
        return
    end

    local file = self._file
    if not file then
        return
    end

    local url = tostring(file.url)

    -- Right click: context menu (на отпускании кнопки, как в GUI)
    if event.is_right then
        if not up then
            return
        end

        last_left_click = nil

        ya.emit("reveal", { Url(url) })
        RMenu:show(event, file)

        return
    end

    if up or not event.is_left then
        return
    end

    local now = get_time()

    -- Double click
    if last_left_click
        and last_left_click.url == url
        and now - last_left_click.time <= DOUBLE_CLICK_INTERVAL
    then
        last_left_click = nil

        ya.emit("reveal", { Url(url) })

        if file.cha.is_dir then
            ya.emit("enter", {})
        else
            ya.emit("open", {
                hovered = true,
            })
        end

        return
    end

    -- Single click
    last_left_click = {
        url = url,
        time = now,
    }

    ya.emit("reveal", { Url(url) })
end


-- =========================================
-- Header: rovr-like top bar
-- =========================================

Layout = Layout or {
    current_x = 0,
    current_w = 0,
    preview_x = 0,
    preview_w = 0,
    pinned_x = 0,
    pinned_w = 0,
}

local NAV = {
    { id = "leave",   text = " ↑ " },
    { id = "back",    text = " ← " },
    { id = "forward", text = " → " },
    { id = "refresh", text = " ⟳ " },
}

local function nav_width()
    local w = 0

    for _, n in ipairs(NAV) do
        w = w + ui.Line(n.text):width()
    end

    return w
end

local function current_pane(header)
    if Layout and Layout.current_w and Layout.current_w > 0 then
        return Layout.current_x, Layout.current_w
    end

    return header._area.x, header._area.w
end

local function header_parts(header)
    local area = header._area
    local right = header:count()
    local right_w = type(right) == "string" and 0 or right:width()

    local cx, cw = current_pane(header)

    -- Pinned label
    local pinned_x = Layout and Layout.pinned_x or area.x
    local pinned_w = Layout and Layout.pinned_w or 0
    local pin_label = "Pinned"
    local pin_label_w = ui.Line(pin_label):width()
    local show_pin = pinned_w >= pin_label_w

    -- Files label
    local files_label = "Files"
    local files_label_w = ui.Line(files_label):width()
    local show_files = cw >= files_label_w

    -- Preview label
    local preview_x = Layout and Layout.preview_x or 0
    local preview_w = Layout and Layout.preview_w or 0
    local preview_label = "Folder Preview"
    local preview_label_w = ui.Line(preview_label):width()
    local show_preview = preview_w >= preview_label_w
        and preview_x >= cx + cw
        and preview_x + preview_label_w <= area.x + area.w - right_w - 1

    -- Address
    local cwd = ya.readable_path(tostring(header._current.cwd)) .. header:flags()
    local path = ""

    if cw >= 2 then
        path = ui.truncate(cwd, { max = cw, rtl = true })
    end

    local path_w = ui.Line(path):width()

    return {
        area = area,
        right = right,
        right_w = right_w,
        pin_x = pinned_x,
        pin_label = pin_label,
        show_pin = show_pin,
        files_x = cx,
        files_label = files_label,
        show_files = show_files,
        path_x = cx,
        path = path,
        path_w = path_w,
        preview_x = preview_x,
        preview_label = preview_label,
        show_preview = show_preview,
    }
end

function Header:redraw()
    local g = header_parts(self)
    self._right_width = g.right_w

    local nav_style = style_with(th.mgr.cwd)
    local label_style = style_with(th.which.desc)
    local addr_style = style_with(th.mgr.cwd)
    local area = g.area

    local function line_at(y, segments)
        table.sort(segments, function(a, b) return a.x < b.x end)

        local spans = {}
        local cursor = area.x

        for _, seg in ipairs(segments) do
            if seg.text ~= "" and seg.x >= cursor and seg.x + seg.w <= area.x + area.w then
                if seg.x > cursor then
                    spans[#spans + 1] = ui.Span(string.rep(" ", seg.x - cursor))
                end

                spans[#spans + 1] = ui.Span(seg.text):style(seg.style)
                cursor = seg.x + seg.w
            end
        end

        return ui.Line(spans):area(ui.Rect {
            x = area.x,
            y = y,
            w = area.w,
            h = 1,
        })
    end

    local navs = {}
    local x = area.x
    for _, n in ipairs(NAV) do
        local w = ui.Line(n.text):width()
        navs[#navs + 1] = { x = x, text = n.text, style = nav_style, w = w }
        x = x + w
    end

    local labels = {}
    if g.show_pin then
        labels[#labels + 1] = {
            x = g.pin_x,
            text = g.pin_label,
            style = label_style,
            w = ui.Line(g.pin_label):width(),
        }
    end
    if g.show_files then
        labels[#labels + 1] = {
            x = g.files_x,
            text = g.files_label,
            style = label_style,
            w = ui.Line(g.files_label):width(),
        }
    end
    if g.show_preview then
        labels[#labels + 1] = {
            x = g.preview_x,
            text = g.preview_label,
            style = label_style,
            w = ui.Line(g.preview_label):width(),
        }
    end

    local addr = {}
    if g.path_w > 0 then
        addr[#addr + 1] = {
            x = g.path_x,
            text = g.path,
            style = addr_style,
            w = g.path_w,
        }
    end

    local elements = {
        line_at(area.y, navs),
    }

    if area.h >= 2 then
        elements[#elements + 1] = line_at(area.y + 1, labels)

        if g.right and g.right ~= "" then
            elements[#elements + 1] = ui.Line(g.right):area(ui.Rect {
                x = area.x,
                y = area.y + 1,
                w = area.w,
                h = 1,
            }):align(ui.Align.RIGHT)
        end
    end

    if area.h >= 3 then
        elements[#elements + 1] = line_at(area.y + 2, addr)
    end

    return elements
end

function Header:click(event, up)
    if up or not event.is_left then
        return
    end

    local area = self._area
    local row = event.y - area.y

    if row == 0 then
        local x = area.x

        for _, n in ipairs(NAV) do
            local w = ui.Line(n.text):width()

            if event.x >= x and event.x < x + w then
                if n.id == "leave" then
                    ya.emit("leave", {})
                elseif n.id == "back" then
                    ya.emit("back", {})
                elseif n.id == "forward" then
                    ya.emit("forward", {})
                elseif n.id == "refresh" then
                    ya.emit("refresh", {})
                end

                return
            end

            x = x + w
        end
    elseif row == 2 then
        local g = header_parts(self)
        if g.path_w > 0 and event.x >= g.path_x and event.x < g.path_x + g.path_w then
            ya.emit("cd", { interactive = true })
        end
    end
end

local HEADER_HEIGHT = 3

function Root:layout()
    self._chunks = ui.Layout()
        :direction(ui.Layout.VERTICAL)
        :constraints({
            ui.Constraint.Length(HEADER_HEIGHT),
            ui.Constraint.Length(Tabs.height()),
            ui.Constraint.Fill(1),
            ui.Constraint.Length(1),
        })
        :split(self._area)
end

local root_build = Root.build
function Root:build()
    self:layout()
    return root_build(self)
end

function Current:empty()
    local s

    if self._folder.files.filter then
        s = "No filter results"
    else
        local done, err = self._folder.stage()
        s = not done and "Loading..."
            or not err and "No items"
            or string.format("Error: %s", err)
    end

    return {
        ui.Text({ ui.Line { s } }):area(self._area):wrap(ui.Wrap.YES),
        table.unpack(Dnd:new(self._area):redraw()),
    }
end


function Current:redraw()
    local files = self._folder.window

    if #files == 0 then
        return self:empty()
    end

    local left, right = {}, {}

    for _, f in ipairs(files) do
        local entity = Entity:new(f)

        left[#left + 1] = entity:redraw()
        right[#right + 1] = Linemode:new(f):redraw()

        local max = math.max(
            0,
            self._area.w - right[#right]:width()
        )

        left[#left]:truncate {
            max = max,
            ellipsis = entity:ellipsis(max),
        }
    end

    return {
        ui.Text(left):area(self._area),
        ui.Text(right):area(self._area):align(ui.Align.RIGHT),
        table.unpack(Dnd:new(self._area):redraw()),
    }
end


-- =========================================
-- Mouse clicks in current directory panel
-- =========================================

function Current:click(event, up)
    if event.is_middle then
        return
    elseif up and not event.is_right then
        return
    elseif event.is_back then
        return ya.emit("back", {})
    elseif event.is_forward then
        return ya.emit("forward", {})
    end

    local y = event.y - self._area.y + 1
    local file = self._folder.window[y]

    if file then
        Entity:new(file):click(event, up)
    elseif event.is_right and up then
        RMenu:show_bg(event)
    end
end


-- =========================================================
-- Закреплённые папки в левой колонке (Pinned)
-- =========================================================

Pinned = { _id = "pinned" }

Pinned.default_bookmarks = {
    { label = "dotfiles",  path = "~/dotfiles" },
    { label = "config",    path = "~/.config" },
    { label = "Pictures",  path = "~/Pictures" },
    { label = "Downloads", path = "~/Downloads" },
    { label = "Documents", path = "~/Documents" },
}

local function pinned_load()
    local path = (os.getenv("HOME") or "") .. "/.config/yazi/pinned.lua"
    local f = io.open(path, "r")
    if not f then
        return Pinned.default_bookmarks
    end

    local src = f:read("*a")
    f:close()

    local chunk = load(src, "@" .. path)
    if not chunk then
        return Pinned.default_bookmarks
    end

    local ok, list = pcall(chunk)
    if ok and type(list) == "table" then
        return list
    end

    return Pinned.default_bookmarks
end

local function pinned_expand(p)
    return (p:gsub("^~", os.getenv("HOME") or ""))
end

-- Ширина сайдбара: адаптивная, но не даём Current стать слишком узким.
local PINNED_MAX_WIDTH = 24
local PINNED_MIN_WIDTH = 12
local PINNED_MIN_CURRENT = 30

local function pinned_width(current_width)
    local sw = math.min(PINNED_MAX_WIDTH, math.floor(current_width * 0.35))
    sw = math.max(PINNED_MIN_WIDTH, sw)

    if current_width - sw - 1 < PINNED_MIN_CURRENT then
        sw = current_width - PINNED_MIN_CURRENT - 1
    end

    if sw < PINNED_MIN_WIDTH or sw >= current_width then
        return 0
    end

    return sw
end

function Pinned:new(area, tab)
    Pinned.bookmarks = Pinned.bookmarks or pinned_load()

    return setmetatable({
        _area = area,
        _tab = tab,
    }, { __index = self })
end

function Pinned:reflow() return { self } end

function Pinned:redraw()
    local a = self._area
    if not a or a.w < 2 or a.h < 1 then
        return {}
    end

    local w, h = a.w, a.h
    local symbol = th.mgr.border_symbol
    if not symbol or symbol == "" then
        symbol = "│"
    end

    local border_style = style_with(th.mgr.border_style)
    local item_style = style_with(th.mgr.cwd)

    local function framed(text, style)
        return ui.Line {
            ui.Span(truncate_fit(text, w - 1)):style(style),
            ui.Span(symbol):style(border_style),
        }
    end

    local lines = {}
    local icon = string.char(0xEE, 0x97, 0xBF) -- U+E5FF, папка Nerd Font
    local row = 1

    for _, p in ipairs(Pinned.bookmarks or {}) do
        if row > h then
            break
        end

        lines[row] = framed(" " .. icon .. " " .. p.label, item_style)
        row = row + 1
    end

    while row <= h do
        lines[row] = framed("", border_style)
        row = row + 1
    end

    return { ui.Text(lines):area(a) }
end

function Pinned:click(event, up)
    if not event.is_left or not up then
        return
    end

    local row = event.y - self._area.y
    local bookmarks = Pinned.bookmarks or {}

    if row >= 0 and row < #bookmarks then
        ya.emit("cd", { target = pinned_expand(bookmarks[row + 1].path) })
    end
end

function Pinned:scroll(event, step) end

function Pinned:touch(event, step) end

-- Сайдбар занимает левую часть Current; Parent скрыт через ratio = [0, 4, 3].
local tab_build = Tab.build
function Tab:build()
    tab_build(self)

    -- Защита от накопления Pinned, если build вызывается повторно.
    for i = #self._children, 1, -1 do
        if self._children[i]._id == "pinned" then
            table.remove(self._children, i)
        end
    end

    local current
    for _, c in ipairs(self._children) do
        if c._id == "current" then
            current = c
            break
        end
    end

    if not current then
        return
    end

    local area = current._area
    local sw = pinned_width(area.w)

    Layout = {
        current_x = area.x,
        current_w = area.w,
        preview_x = self._chunks[3].x,
        preview_w = self._chunks[3].w,
        pinned_x = area.x,
        pinned_w = 0,
    }

    if sw <= 0 then
        return
    end

    local pinned_area = ui.Rect {
        x = area.x,
        y = area.y,
        w = sw,
        h = area.h,
    }

    current._area = ui.Rect {
        x = area.x + sw + 1,
        y = area.y,
        w = area.w - sw - 1,
        h = area.h,
    }

    Layout.current_x = current._area.x
    Layout.current_w = current._area.w
    Layout.pinned_x = pinned_area.x
    Layout.pinned_w = sw

    self._children[#self._children + 1] = Pinned:new(pinned_area, self._tab)
end


-- =========================================================
-- Контекстное меню по правой кнопке (Lua-оверлей)
-- =========================================================

RMenu = {
    open = false,
    items = {},
    sel = 1,
    rect = nil,
    area = nil,
    target = nil,
    is_dir = false,
    background = false,
}

-- Список открывалок. Он дублирует [opener] edit из yazi.toml:
-- Lua-API yazi не отдаёт [opener]/[open] правила, поэтому при изменении
-- yazi.toml поправь и этот список.
local OPENERS = {
    { label = "Zed Editor", cmd = "zeditor %s" },
    { label = "TTT Editor", cmd = "kitty -e ttt %s" },
    { label = "Nano Editor", cmd = "kitty -e nano %s" },
    { label = "xdg-open", cmd = "xdg-open %s" },
}

local FILE_MENU = {
    { label = "Открыть", act = "open" },
    { label = "Открыть с…", act = "open_with" },
    { label = "Папку в новой вкладке", act = "open_tab", only_dir = true },
    { label = "Закрепить папку", act = "pin" },
    { sep = true },
    { label = "Копировать путь", act = "copy_path" },
    { label = "Копировать имя", act = "copy_name" },
    { sep = true },
    { label = "Переименовать", act = "rename" },
    { label = "В корзину", act = "trash" },
    { label = "Удалить навсегда", act = "delete", danger = true },
    { sep = true },
    { label = "Создать файл/папку", act = "create" },
}

local BG_MENU = {
    { label = "Создать файл/папку", act = "create" },
    { label = "Закрепить текущую папку", act = "pin" },
    { label = "Вставить", act = "paste" },
    { sep = true },
    { label = "Показать скрытые", act = "hidden" },
    { label = "Обновить", act = "refresh" },
}

local function menu_reveal(menu)
    if menu.target then
        ya.emit("reveal", { Url(menu.target) })
    end
end

local MENU_ACTIONS = {}

function MENU_ACTIONS.open(menu)
    menu_reveal(menu)

    if menu.is_dir then
        ya.emit("enter", {})
    else
        ya.emit("open", { hovered = true })
    end
end

function MENU_ACTIONS.open_with(menu)
    menu:show_open_with(menu.anchor)
end

function MENU_ACTIONS.opener(menu, item)
    local op = OPENERS[item.idx]
    if not op or not menu.target then
        return
    end

    local cmd = op.cmd:gsub("%%s", function()
        return ya.quote(menu.target)
    end)

    ya.emit("shell", { cmd, orphan = true })
end

function MENU_ACTIONS.menu_back(menu)
    menu:show_file_menu(menu.anchor)
end

function MENU_ACTIONS.open_tab(menu)
    if menu.target then
        ya.emit("tab_create", { Url(menu.target) })
    end
end

function MENU_ACTIONS.pin(menu)
    ya.emit("plugin", { "pin", menu:pin_target() })
end

function MENU_ACTIONS.copy_path(menu)
    menu_reveal(menu)
    ya.emit("copy", { "path", hovered = true })
end

function MENU_ACTIONS.copy_name(menu)
    menu_reveal(menu)
    ya.emit("copy", { "filename", hovered = true })
end

function MENU_ACTIONS.rename(menu)
    menu_reveal(menu)
    ya.emit("rename", { hovered = true, cursor = "before_ext" })
end

function MENU_ACTIONS.trash(menu)
    menu_reveal(menu)
    ya.emit("remove", { hovered = true })
end

function MENU_ACTIONS.delete(menu)
    menu_reveal(menu)
    ya.emit("remove", { hovered = true, permanently = true })
end

function MENU_ACTIONS.create(menu)
    ya.emit("create", {})
end

function MENU_ACTIONS.paste(menu)
    ya.emit("paste", {})
end

function MENU_ACTIONS.hidden(menu)
    ya.emit("hidden", { "toggle" })
end

function MENU_ACTIONS.refresh(menu)
    ya.emit("refresh", {})
end

function RMenu:run(act, item)
    local fn = MENU_ACTIONS[act]
    if fn then
        fn(self, item)
    end
end

local MOTION_ON = false

function RMenu:motion(on)
    if on == MOTION_ON then
        return
    end

    local tty = io.open("/dev/tty", "w")
    if not tty then
        return
    end

    -- 1003 и 1000/1002 взаимоисключающие: после выключения any-motion
    -- нужно вернуть обычный mouse capture, иначе клики перестают приходить.
    tty:write(on and "\27[?1003h" or "\27[?1003l\27[?1000h\27[?1002h\27[?1015h\27[?1006h")
    tty:flush()
    tty:close()

    MOTION_ON = on
end

function RMenu:show_items(event, items, opts)
    local area = self.area
    if not area or #items == 0 then
        return
    end

    local max_label = 0
    for _, item in ipairs(items) do
        if not item.sep then
            max_label = math.max(max_label, ui.Line(item.label):width())
        end
    end

    local w = math.max(24, max_label + 6)
    w = math.min(w, area.w - 2)

    local h = #items + 2
    if w < 10 or h > area.h then
        return
    end

    local x, y = event.x, event.y
    if x + w > area.x + area.w then
        x = area.x + area.w - w
    end
    if y + h > area.y + area.h then
        y = area.y + area.h - h
    end

    x = math.max(area.x, x)
    y = math.max(area.y, y)

    self.items = items
    self.rect = ui.Rect { x = x, y = y, w = w, h = h }
    self.anchor = { x = x, y = y }
    self.sel = 1
    self.target = opts.target
    self.is_dir = opts.is_dir == true
    self.background = opts.background == true
    self.open = true

    self:motion(true)
    ui.render()
end

function RMenu:pin_target()
    if self.is_dir and self.target then
        return self.target
    end

    return tostring(cx.active.current.cwd)
end

function RMenu:pin_short()
    local path = self:pin_target()
    local home = os.getenv("HOME") or ""

    if home ~= "" and path:sub(1, #home + 1) == home .. "/" then
        return "~/" .. path:sub(#home + 2)
    end

    return path
end

function RMenu:is_pinned()
    local target = self:pin_short()

    for _, bookmark in ipairs(Pinned.bookmarks or {}) do
        if bookmark.path == target then
            return true
        end
    end

    return false
end

function RMenu:pin_label()
    local noun = self.is_dir and "папку" or "текущую папку"
    local verb = self:is_pinned() and "Открепить " or "Закрепить "

    return verb .. noun
end

function RMenu:file_items()
    local items = {}

    for _, item in ipairs(FILE_MENU) do
        if not item.only_dir or self.is_dir then
            if item.act == "pin" then
                items[#items + 1] = { label = self:pin_label(), act = "pin" }
            else
                items[#items + 1] = item
            end
        end
    end

    return items
end

function RMenu:bg_items()
    local items = {}

    for _, item in ipairs(BG_MENU) do
        if item.act == "pin" then
            items[#items + 1] = { label = self:pin_label(), act = "pin" }
        else
            items[#items + 1] = item
        end
    end

    return items
end

function RMenu:show(event, file)
    self.target = tostring(file.url)
    self.is_dir = file.cha.is_dir

    self:show_items(event, self:file_items(), {
        target = self.target,
        is_dir = self.is_dir,
        background = false,
    })
end

function RMenu:show_file_menu(anchor)
    self:show_items(anchor or self.anchor, self:file_items(), {
        target = self.target,
        is_dir = self.is_dir,
        background = false,
    })
end

function RMenu:show_open_with(anchor)
    local items = {}

    for i, op in ipairs(OPENERS) do
        items[#items + 1] = {
            label = op.label,
            act = "opener",
            idx = i,
        }
    end

    items[#items + 1] = { sep = true }
    items[#items + 1] = { label = "Назад", act = "menu_back" }

    self:show_items(anchor or self.anchor, items, {
        target = self.target,
        is_dir = self.is_dir,
        background = false,
    })
end

function RMenu:show_bg(event)
    self.target = nil
    self.is_dir = false

    self:show_items(event, self:bg_items(), {
        target = nil,
        is_dir = false,
        background = true,
    })
end

function RMenu:close()
    if not self.open then
        return
    end

    self.open = false
    self.rect = nil
    self.items = {}

    self:motion(false)
    ui.render()
end

function RMenu:handle(event, up)
    if not self.open or not self.rect then
        return false
    end

    local r = self.rect
    local inside = event.x >= r.x and event.x < r.x + r.w
        and event.y >= r.y and event.y < r.y + r.h

    if not inside then
        self:close()
        return false
    end

    if event.is_right or event.is_middle then
        self:close()
        return true
    end

    if not event.is_left then
        return true
    end

    if up then
        return true
    end

    local item = self.items[event.y - r.y]
    self:close()

    if item and not item.sep then
        self:run(item.act, item)
    end

    return true
end

function RMenu:move(delta)
    if not self.open or #self.items == 0 then
        return
    end

    local n = #self.items
    local i = self.sel or (delta > 0 and 0 or n + 1)

    for _ = 1, n do
        i = i + delta
        if i < 1 then
            i = n
        elseif i > n then
            i = 1
        end

        if not self.items[i].sep then
            self.sel = i
            ui.render()
            return
        end
    end
end

function RMenu:activate()
    if not self.open then
        return
    end

    local item = self.items[self.sel]
    if not item or item.sep then
        return
    end

    self:close()
    self:run(item.act, item)
end

function RMenu:redraw()
    if not self.open or not self.rect then
        self:motion(false)
        return {}
    end

    local r = self.rect
    local inner_w = r.w - 2
    if inner_w < 1 then
        return {}
    end

    local border_style = style_with(th.pick.border)
    local elements = { ui.Clear(r) }
    local lines = {
        ui.Line {
            ui.Span("╭"):style(border_style),
            ui.Span(string.rep("─", inner_w)):style(border_style),
            ui.Span("╮"):style(border_style),
        },
    }

    for i, item in ipairs(self.items) do
        if item.sep then
            lines[#lines + 1] = ui.Line {
                ui.Span("├"):style(border_style),
                ui.Span(string.rep("─", inner_w)):style(border_style),
                ui.Span("┤"):style(border_style),
            }
        else
            local selected = i == self.sel
            local fg = item.danger and th.notify.title_error
                or (selected and th.pick.active or th.pick.inactive)

            local label_style = style_with(fg)

            local marker = selected and " " or "  "
            local label_w = math.max(1, inner_w - 4)
            local label = truncate_fit(item.label, label_w)

            lines[#lines + 1] = ui.Line {
                ui.Span("│"):style(border_style),
                ui.Span(" "):style(label_style),
                ui.Span(marker):style(label_style),
                ui.Span(label):style(label_style),
                ui.Span(" "):style(label_style),
                ui.Span("│"):style(border_style),
            }
        end
    end

    lines[#lines + 1] = ui.Line {
        ui.Span("╰"):style(border_style),
        ui.Span(string.rep("─", inner_w)):style(border_style),
        ui.Span("╯"):style(border_style),
    }

    elements[#elements + 1] = ui.Text(lines):area(r)

    return elements
end


-- Root: клики/скролл/перерисовка с учётом меню.

local root_click = Root.click
function Root:click(event, up)
    RMenu.area = self._area

    if RMenu.open and RMenu:handle(event, up) then
        return
    end

    return root_click(self, event, up)
end

local root_scroll = Root.scroll
function Root:scroll(event, step)
    if RMenu.open then
        RMenu:close()
        return
    end

    return root_scroll(self, event, step)
end

local root_move = Root.move
function Root:move(event)
    if RMenu.open and RMenu.rect then
        local r = RMenu.rect
        local inside = event.x >= r.x and event.x < r.x + r.w
            and event.y >= r.y and event.y < r.y + r.h

        if inside then
            local idx = event.y - r.y
            local item = RMenu.items[idx]

            if item and not item.sep and RMenu.sel ~= idx then
                RMenu.sel = idx
                ui.render()
            end
        end
    end

    if root_move then
        return root_move(self, event)
    end
end

local root_redraw = Root.redraw
function Root:redraw()
    RMenu.area = self._area

    local elements = root_redraw(self) or {}

    if RMenu.open then
        for _, e in ipairs(RMenu:redraw()) do
            elements[#elements + 1] = e
        end
    end

    return elements
end
