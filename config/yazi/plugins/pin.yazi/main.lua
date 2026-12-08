--- @sync entry

-- pin.yazi — закрепить/открепить текущую папку
-- Список хранится в ~/.config/yazi/pinned.lua и читается компонентом Pinned.

local M = {}

ya.err("[pin] module loaded")

local HOME = os.getenv("HOME") or ""
local FILE = HOME .. "/.config/yazi/pinned.lua"

local function shorten(p)
	local prefix = HOME .. "/"
	if p:sub(1, #prefix) == prefix then
		return "~/" .. p:sub(#prefix + 1)
	end
	return p
end

local function read_list()
	local f = io.open(FILE, "r")
	if f then
		local src = f:read("*a")
		f:close()

		local chunk = load(src, "@" .. FILE)
		if chunk then
			local ok, list = pcall(chunk)
			if ok and type(list) == "table" then
				return list
			end
		end
	end

	-- файла нет — берём текущий список (дефолты) и копируем
	local list = {}
	if Pinned and Pinned.bookmarks then
		for i, e in ipairs(Pinned.bookmarks) do
			list[i] = { label = e.label, path = e.path }
		end
	end
	return list
end

local function save(list)
	local f, err = io.open(FILE, "w")
	if not f then
		ya.notify {
			title = "Pin",
			content = "Не могу записать " .. FILE .. ": " .. tostring(err),
			timeout = 5,
			level = "error",
		}
		return
	end

	f:write("-- закреплённые папки (управляется плагином pin)\nreturn {\n")
	for _, e in ipairs(list) do
		f:write(string.format("\t{ label = %q, path = %q },\n", e.label, e.path))
	end
	f:write("}\n")
	f:close()
end

function M:entry()
	ya.err("[pin] entry")
	local cwd = tostring(cx.active.current.cwd)
	local target = shorten(cwd)
	ya.err("[pin] cwd", cwd, target)
	local list = read_list()

	local idx
	for i, e in ipairs(list) do
		if e.path == target then
			idx = i
			break
		end
	end

	if idx then
		table.remove(list, idx)
		ya.notify { title = "Pin", content = "Убрано: " .. target, timeout = 3 }
	else
		local label = cwd:match("([^/]+)$") or cwd
		list[#list + 1] = { label = label, path = target }
		ya.notify { title = "Pin", content = "Закреплено: " .. target, timeout = 3 }
	end

	save(list)
	ya.err("[pin] saved", FILE, #list)
	if Pinned then
		Pinned.bookmarks = list
	end
	ya.emit("refresh")
end

return M
