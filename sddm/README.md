# SDDM theme «ark»

Тема экрана входа для SDDM: обои из текущей темы Quickshell, палитры
Dracula / Tokyo Night с переключателем, поля логина и пароля, кнопка
«Войти» и три кнопки питания.

> **NixOS:** `install-sddm.sh` — только для Arch. На NixOS тема собирается
> пакетом `nix/sddm.nix` и лежит в `/run/current-system/sw/share/sddm/themes/ark`;
> `/etc/sddm.conf.d` не используется. Проверка там:
> `sddm-greeter-qt6 --test-mode --theme /run/current-system/sw/share/sddm/themes/ark`.
> Обновить обои на NixOS — поменять `defaultWallpaper` в `nix/sddm.nix`
> и выполнить `nixos-rebuild switch`.

## Установка

На новой системе (после `install-v2.sh`):

```bash
cd ~/dotfiles
sudo ./sddm/install-sddm.sh --enable
```

`--enable` ставит тему, пишет `/etc/sddm.conf.d/ark.conf` и включает
`sddm.service` как экран входа. Без `--enable` тема просто устанавливается,
текущий DM не меняется.

Через основной установщик:

```bash
./install-v2.sh
```

## Обои

По умолчанию берутся из `~/.config/quickshell/wallpaper.txt` (то, что
сейчас стоит в системе), иначе — `extras/Wallpapers/wallhaven-x6yg5l.png`.
Явно:

```bash
sudo ./sddm/install-sddm.sh --wallpaper /path/to/image.png
```

После смены обоев (например, через `set-theme`) фон SDDM нужно обновить
повторным запуском:

```bash
sudo ./sddm/install-sddm.sh --theme-only
```

## Проверка без выхода из сессии

```bash
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/ark
```

Это откроет гретер обычным окном в текущем Hyprland. В тестовом режиме
кнопки питания не выполняют реальных действий, а `sddm.canSuspend`
может быть `false` — это нормально.

## Откат

```bash
sudo systemctl disable sddm
```

Дальше поставьте и включите любой другой менеджер входа.
