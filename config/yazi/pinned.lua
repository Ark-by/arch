-- Закреплённые папки (управляется плагином pin, Ctrl+P).
-- Файл лежит в dotfiles и читается компонентом Pinned.
return {
	{ label = "dotfiles",  path = "~/dotfiles" },
	{ label = "config",    path = "~/.config" },
	{ label = "Pictures",  path = "~/Pictures" },
	{ label = "Downloads", path = "~/Downloads" },
	{ label = "Documents", path = "~/Documents" },
}
