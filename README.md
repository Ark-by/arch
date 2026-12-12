# Ark-by · arch → nix

Два способа поставить одно и то же окружение (Hyprland + Quickshell + SDDM ark +
yazi/kitty/zed/fish + свои темы):

| Ветка | Для чего | Установка |
|---|---|---|
| `links` | Arch Linux | `./install-v2.sh` (после установки Arch) |
| `nix` | NixOS 26.11 | `sudo ./deploy.sh` (на уже установленном NixOS) |

## NixOS — быстрый старт

```sh
git clone -b nix https://github.com/Ark-by/arch.git ~/arch
cd ~/arch
sudo ./deploy.sh --dry-run   # посмотреть, что будет записано
sudo ./deploy.sh             # применить
sudo reboot
```

Что делает `deploy.sh`: бэкап `/etc/nixos`, копия `hardware-configuration.nix`,
генерация `nix/machine.nix` (пользователь/хост/пояс/загрузчик/stateVersion) и
`nixos-rebuild switch --flake "path:$HOME/arch#nixos"`.

Всё остальное — конфиги, темы, скрипты, тема SDDM, Firefox chrome, обои —
осталось теми же файлами репозитория; home-manager линкует их в `~/.config`
живыми симлинками, поэтому `set-theme` и правки работают как на Arch.

📖 Подробно: [nix/README.md](nix/README.md) — что перенесено, что нет, откат,
обновление с 26.05 (stateVersion), установка с ISO.

## Структура

```
config/          конфиги приложений (hypr, quickshell, kitty, yazi, zed, themes…)
extras/          скрипты (local-bin) и обои (Wallpapers)
sddm/            тема экрана входа «ark» + Arch-установщик темы
Firefox/         userChrome.css, userContent.css, policies.json
install-v2.sh    установка на Arch
link-dotfiles.sh симлинки repo → ~/.config (Arch)
flake.nix        NixOS-флейк (ветка nix)
nix/             модули NixOS + home-manager + README
deploy.sh        установка/переключение на NixOS
```
