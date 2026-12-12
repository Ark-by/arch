# 🧊 NixOS-слой для ветки `nix`

Этот каталог — «перебор» ветки `nix` под NixOS: те же конфиги, те же темы,
тот же SDDM и Quickshell, что на Arch, но система собирается декларативно.

> В этом клоне репозиторий лежит в `/home/ark/dotfiles` (это записано в
> `nix/machine.nix`, `ark.repoDir`). Ниже в примерах встречается `~/arch` —
> это «каталог репозитория», подставьте свой путь.

| | Arch (ветка `links`) | NixOS (ветка `nix`) |
|---|---|---|
| пакеты | `packages.txt` + `aur.txt`, `pacman`/`yay` | системные — `nix/system.nix`, пользовательские — `home.packages` в `nix/home.nix` |
| конфиги | `install-v2.sh` копирует `config/` в `~/.config` | home-manager линкует их **живыми симлинками** |
| темы | `set-theme` пишет в `~/.config` | то же, но пишет в репозиторий через симлинк |
| экран входа | `sddm/install-sddm.sh` копирует тему | пакет `sddm-theme-ark` + модуль SDDM |
| uinput/RustDesk | ручные `udev`/`modprobe` | `services.udev.extraRules` + `boot.kernelModules` |
| NVIDIA | `nvidia-open` из репозитория | `hardware.nvidia.open = true` |
| файрвол | `ufw` | `networking.firewall` (штатный, `ufw` на NixOS не нужен) |
| обновление | `pacman -Syu` | `nixos-rebuild switch` + поколения/откат |

---

## 1. Что нужно

- NixOS **26.11** «Zokor» (или 26.05 при обновлении — тогда `stateVersion`
  остаётся `26.05`), x86_64, UEFI, btrfs (установлен и грузится);
- репозиторий склонирован, например в `/home/ark/arch` (путь важен — из него
  home-manager делает симлинки);
- интернет: первый rebuild тянет ~2–3 ГБ (zed, firefox, quickshell, rustdesk);
- ~10 ГБ свободно на `/nix`.

## 2. Быстрый старт

> ⚠️ Перед первым запуском: старый `/etc/nixos/configuration.nix` перестаёт
> участвовать в сборке — источником истины становится `nix/`. Дополнительные
> пользователи, принтеры, docker и прочее из старого конфига перенесите в
> `nix/system.nix` (бэкап `/etc/nixos` deploy.sh делает сам).

```sh
cd ~/arch                  # корень этого репозитория
sudo ./deploy.sh --dry-run # посмотреть, что будет записано (ничего не меняет)
sudo ./deploy.sh           # бэкап /etc/nixos, machine.nix, nixos-rebuild switch
sudo reboot
```

`deploy.sh` сам:

1. копирует `/etc/nixos/hardware-configuration.nix` → `nix/hardware-configuration.nix`;
2. определяет пользователя, hostname, часовой пояс, `stateVersion` и загрузчик
   (`grub`/`systemd-boot`) и пишет `nix/machine.nix`;
3. собирает систему:

```sh
NIX_CONFIG="experimental-features = nix-command flakes" \
  nixos-rebuild switch --flake "path:/home/ark/arch#nixos"
```

(путь — ваш клон репозитория; `deploy.sh` подставляет его сам)

Если что-то пошло не так на этапе `machine.nix` — поправьте значения в
`nix/machine.nix` руками и повторите `sudo ./deploy.sh`.

Первый rebuild скачивает ~2–3 ГБ и собирает RustDesk (10–20 минут). После
успешного переключения появится `flake.lock` — закоммитьте его, чтобы версии
nixpkgs/home-manager зафиксировались.

> `path:` вместо `.#` — чтобы Nix не требовал делать `git add` на
> `hardware-configuration.nix` и `machine.nix` (в git-режиме незакоммиченные
> файлы в сборку не попадают).

## 3. Что изменилось в самих конфигах

Минимальные правки, без которых на NixOS не работает:

| Файл | Было (Arch) | Стало (NixOS) |
|---|---|---|
| `config/hypr/hyprland.lua` | `hl.exec_cmd("bash -c 'systemctl --user start hyprpolkitagent … \|\| /usr/lib/hyprpolkitagent/…'")` | `systemctl --user start hyprpolkitagent` (юнит объявлен в `nix/home.nix`) |
| `config/hypr/hyprland.lua` | PATH без `~/.local/bin` | `hl.env("PATH", …)` — иначе `yt`/`set-theme` не находятся из Quickshell |
| `extras/local-bin/yt` | `PATH=/usr/local/bin:/usr/bin:/bin` | `PATH=/run/current-system/sw/bin:/run/wrappers/bin:…` |
| `config/quickshell/Bar.qml` | логотип Arch (`\uf303`) | логотип NixOS (`\uf313`), убрана кнопка «Обход блокировок» |
| `config/quickshell/SettingsWindow.qml` | 3 страницы, включая «Пакеты» (pacman) | 2 страницы: темы и обои (пакеты на NixOS декларативные) |
| `config/quickshell/shell.qml` | подключён `ServicesMenu` (zapret2/WARP) | не подключён (служб нет) |
| `config/yazi/yazi.toml`, `config/yazi/init.lua` | пункт «TTT Editor» | убран (ttt нет в nixpkgs) |
| `extras/local-bin/set-theme` | всегда пишет `hyprlogin.conf` | только если hyprlogin установлен |

Остальное (`hyprland.lua` — кроме PATH/polkit, `keybinds.lua`, остальные QML,
`zed/*`, `kitty/*`, `themes/*`, `sddm/ark/*`, `Firefox/*`) — без изменений.

## 4. Структура NixOS-слоя

```
flake.nix              flake: nixpkgs 26.11 + home-manager release-26.11
deploy.sh              установка/переключение на уже стоящем NixOS
nix/
  options.nix          опции ark.* (username, repoDir, hostname, tz, bootloader…)
  machine.nix          значения этой машины (генерирует deploy.sh)
  hardware.nix         подключает hardware-configuration.nix (копия из /etc/nixos)
  system.nix           загрузчик, сеть, звук, NVIDIA, шрифты, uinput, системные пакеты
  desktop.nix          Hyprland + порталы (ScreenCast → Hyprland, FileChooser → yazi)
  sddm.nix             пакет темы ark + SDDM
  users.nix            пользователь ark + подключение home-manager
  home.nix             симлинки config/ → ~/.config, скрипты, Firefox chrome, обои
```

## 5. Как работают конфиги

`nix/home.nix` использует `mkOutOfStoreSymlink`:

```
~/.config/hypr        -> /home/ark/arch/config/hypr
~/.config/kitty       -> /home/ark/arch/config/kitty
~/.config/quickshell  -> /home/ark/arch/config/quickshell
~/.config/themes      -> /home/ark/arch/config/themes
~/.config/yazi        -> /home/ark/arch/config/yazi
~/.config/zed         -> /home/ark/arch/config/zed
~/.config/fastfetch   -> /home/ark/arch/config/fastfetch
~/.config/fish/{config.fish,functions,conf.d} -> /home/ark/arch/config/fish/…
```

Поэтому:

- `set-theme tokyonight` пишет тему **в репозиторий** (как `link-dotfiles.sh`);
- правки в `~/arch/config/hypr/hyprland.lua` подхватываются Hyprland сразу;
- `nixos-rebuild` не перетирает конфиги (в store лежат только скрипты и CSS).

Если перенесёте репозиторий в другое место — поменяйте `ark.repoDir` в
`nix/machine.nix`, иначе симлинки станут битыми (deploy.sh предупредит).

## 6. После первого входа

```sh
qs --version          # Quickshell 0.3.x
hyprctl version       # Hyprland 0.57.2 (Lua-конфиг)
set-theme dracula     # или Super+T → Themes
fastfetch
```

Ожидается: SDDM с темой ark → сессия Hyprland → бар Quickshell, `Super+R/W/T/A/S`,
`Super+Z` (Zed), обои из `~/Pictures/Wallpapers`, файловый менеджер `Super+E`.

## 7. Отдельные вещи

### RustDesk

Ставится из `rustdesk-flutter` (лучше работает на Wayland, чем sciter-версия).
Пакет свободный (AGPL), но **не кэшируется** — собирается из исходников
(Flutter + Rust), поэтому первый rebuild заметно длиннее (10–20 минут, может и
больше). Отключить: `enableRustdesk = false` в `nix/machine.nix`
(или `sudo ./deploy.sh --no-rustdesk`; при уже существующем `machine.nix`
нужен `--force`).

`/dev/uinput` и группа `input` уже настроены. Для доступа без входа в систему
включите сервис (он объявлен в `nix/system.nix`, но по умолчанию выключен):

```nix
# nix/machine.nix
enableRustdeskService = true;
```

и выполните `sudo ./deploy.sh --rustdesk-service` (флаг включает сервис и
сохраняет значение при `--force`) или поправьте `machine.nix` и запустите
`sudo nixos-rebuild switch --flake "path:<репо>#nixos"` без `deploy.sh`.

Для прямых подключений по IP в файрволе открыт TCP **21118**
(`networking.firewall.allowedTCPPorts` в `nix/system.nix`); в самом RustDesk
нужно включить Direct IP Access (`direct-server=Y`). Наружу порт не пробрасывайте.

ScreenCast идёт через `xdg-desktop-portal-hyprland`, а **RemoteDesktop** (эмуляция
ввода, без неё RustDesk не подключается) — через `xdg-desktop-portal-luminous`:
hyprland-портал этот интерфейс не реализует. Оба прописаны в `nix/desktop.nix`:

```nix
"org.freedesktop.impl.portal.ScreenCast"     = [ "luminous" ];
"org.freedesktop.impl.portal.RemoteDesktop"  = [ "luminous" ];
```

Оба интерфейса — на luminous, потому что hyprland-портал не отдаёт поток
RustDesk (сессия создаётся и тихо умирает). Для остальных приложений
(окна/стрим) luminous тоже подходит: он умеет Monitor и Window.

Проверка после пересборки:
```sh
cat /etc/xdg/xdg-desktop-portal/hyprland-portals.conf
systemctl --user restart xdg-desktop-portal xdg-desktop-portal-hyprland
```

#### RustDesk: не получается выбрать монитор

RustDesk 1.5.x (в 26.11 — 1.5.0) берёт экран через **RemoteDesktop-портал
luminous**, а выбор монитора делает портал **на самом NixOS**, не в Windows-клиенте:

1. **Графический оверлей.** При подключении на экране NixOS появляется выбор
   монитора (WaySip) — нужно кликнуть по нужному физически (или через
   уже открытую локальную сессию).
2. **TUI-хелпер (удобно по SSH).** Запусти в сессии пользователя `ark`:
   ```sh
   lumious_headless_helper
   ```
   и подключись с Windows; в терминале стрелками выбери монитор и Enter.
   Хелпер общается с порталом через `$XDG_RUNTIME_DIR/luminus_selector.sock`
   и может висеть постоянно (Ctrl+C — выход).

   **Важно:** хелпер должен быть запущен **до** подключения. Если RustDesk уже
   подключён — отключи его на Windows и подключись заново, иначе запрос на
   выбор монитора не придёт (сессия портала уже отработала).
3. **RustDesk 1.5.4+** умеет DRM-захват вообще без портала:
   Settings → General → **Use DRM screen capture**. В nixpkgs 26.11 версия
   1.5.0, так что пока это не про нас.

Ограничение luminous: портал отдаёт **один** поток — переключать мониторы в
клиенте «на лету» нельзя, для другого монитора переподключись и выбери его
заново. Если монитор к NixOS не подключён (headless), выбирать нечего — нужен
физический монитор, dummy-заглушка HDMI или виртуальный вывод Hyprland.

### Портал спрашивает «Allow "" to make remote?»

Если RustDesk запущен из терминала, портал получает пустой `app_id` и на каждое
подключение показывает окно с пустым именем. Кнопки: слева `AlwaysAllow`
(недоступна, потому что id пустой), в центре `Deny`, справа `AllowOnce` — нужно
нажать **правую**.

В `nix/home.nix` этот запрос отключён
(`remote_permission_check = false` в
`~/.config/xdg-desktop-portal-luminous/config.toml`). Если подтверждение нужно —
поставьте `true` и запускайте RustDesk из меню приложений: тогда `app_id` будет
не пустым и «Always allow» заработает.

### Раскладка Alt+Shift из RustDesk

RustDesk 1.5 в пользовательской сессии на Wayland отправляет ввод через
RemoteDesktop-портал (luminous). Портал создаёт виртуальную клавиатуру с
жёстко зашитой раскладкой `us` и группой 0, поэтому Alt+Shift с Windows не
переключал на русский (в `hyprctl devices` у
`hl-virtual-keyboard-xdg-desktop-portal-luminous` был `English (US)`).

В `nix/system.nix` подключён патч `nix/pkgs/luminous-keymap.patch`: клавиатура
создаётся как `us,ru`, а Alt+Shift меняет группу раскладки (портал передаёт её
в `modifiers`). После `nixos-rebuild switch` перезайдите/переподключитесь из
Windows — портал перезапустится вместе с сессией.

Ограничение: переключается раскладка **виртуальной** клавиатуры RustDesk;
индикатор в баре обновляется по событию Hyprland `activelayout`, но физическая
клавиатура остаётся на своей раскладке.

### Курсор

На Arch стоял `breeze_cursors` (его же просят GTK-настройки
`~/.config/gtk-3.0/settings.ini`). В NixOS темы не было — Hyprland и GTK
показывали fallback (Adwaita), а RustDesk ругался
`Unable to load from the cursor theme`.

В `nix/system.nix` пакет `breezeCursors` кладёт в системный профиль только
курсоры Breeze (16 МБ, без KDE-стека), а `config/hypr/hyprland.lua` выставляет
`XCURSOR_THEME`/`HYPRCURSOR_THEME`. После перезахода курсор станет Breeze.

`Gdk-Message: Unable to load  from the cursor theme` в логе RustDesk — это его
Flutter/GTK-плагин (пустое имя курсора), на системный курсор не влияет.

### DeepSeek Harness (`dsh web`)

Кнопка DeepSeek в баре запускает `dsh web`, но самого `dsh` в nixpkgs нет:

```sh
npm config set prefix ~/.local
npm install -g @deepseek-ai/dsh
dsh web
```

`~/.local/bin` уже в PATH графической сессии (см. правку в `hyprland.lua`).

**NixOS-особенность:** нативный аддон dsh (`node-addon-require-builtin`)
ищет в машинном коде V8 конкретный байтовый шаблон и узнаёт только официальные
сборки Node. Node из nixpkgs собран с `-fno-omit-frame-pointer` — шаблон не
совпадает, и `dsh web` падает с `Unsupported/no-getter`
([deepseek-harness#690](https://github.com/deepseek-ai/deepseek-harness/discussions/690)).
`--expose-internals` в dsh 0.2.x уже не помогает: аддон требуется жёстко.

Поэтому в flake добавлен пакет `node-official` (официальный тарбол с
nodejs.org, пропатченный `autoPatchelfHook`): активация ставит dsh его npm и
создаёт обёртку `~/.local/bin/dsh`, которая запускает bin официальным Node.
Проверить вручную:

```sh
/run/current-system/sw/bin/dsh web     # обёртка из активации
# или напрямую:
$(nix build --no-link --print-out-paths .#node-official)/bin/node \
  ~/.local/lib/node_modules/@deepseek-ai/dsh/lib/bin.js web
```

### Изоляция приложений (`isolate`)

`extras/local-bin/isolate` запускает команду в `bubblewrap`: приватный `HOME`
на tmpfs, пустой `/tmp`, без сети по умолчанию; видны только `/nix/store`,
`/run/current-system`, `/etc`, `/usr`, `/bin`, GPU и сокеты Wayland/DBus/PipeWire.
Конфиги после выхода удаляются.

```sh
path=$(nix build --no-link --print-out-paths nixpkgs#htop)
isolate "$path/bin/htop"

# с сетью:
isolate --net "$path/bin/app"
```

Ограничение: сокет сессии и GPU пробрасываются, иначе GUI не работает; это
изоляция файлов/процессов, а не «полный сетевой/DBus-межсетевой барьер».
Для ещё более строгой изоляции — `podman run --rm` / `systemd-nspawn --ephemeral`.

### Приложения и home-manager

- **Системный слой** (`nix/system.nix`, `nix/desktop.nix`, `nix/sddm.nix`):
  загрузчик, NVIDIA, PipeWire, NetworkManager, SDDM, порталы, Hyprland,
  firewall, udev, шрифты, политики Firefox — home-manager этим не управляет.
- **Пользовательские приложения**: `home.packages` в `nix/home.nix`.
- **Их конфиги**: `xdg.configFile`/`home.file` (в т.ч. `mkOutOfStoreSymlink`
  на `config/`), либо модули `programs.*`/`services.*`.
- **Не включайте одновременно** `programs.hyprland` (HM) и NixOS-модуль
  Hyprland, `programs.firefox` (HM) и NixOS `programs.firefox` — будет конфликт.
  Hyprland остаётся системным (Lua-конфиг), Firefox — системным (политики).

### Выбор файлов через yazi

`xdg-desktop-portal-termfilechooser` + `yazi-wrapper.sh` в `~/.local/bin`,
конфиг генерируется home-manager'ом с абсолютными путями store. Проверка:

```sh
GDK_DEBUG=portals zenity --file-selection
```

## 8. Что НЕ перенесено (осознанно)

| Что | Почему | Чем заменить |
|---|---|---|
| `ttt` (был в `yazi.toml` как «TTT Editor») | нет в nixpkgs (AUR `ttt-bin`) | `Super+Z` запускает `zeditor`; пункт из yazi убран, остались Zed/Nano |
| страница «Пакеты» в настройках Quickshell | управляла `pacman` | пакеты — `home.packages` в `nix/home.nix` (или системные — в `nix/system.nix`), затем `nixos-rebuild switch` |
| `ufw` | на NixOS нет модуля, конфликтует с nftables | `networking.firewall` |
| `yay`/AUR | не нужны | nixpkgs/оверлей |
| сервисы `zapret2`, `warp-cli` в меню «Обход блокировок» | их нет в системе; меню убрано из бара и `shell.qml` | при необходимости: `cloudflare-warp` из nixpkgs + свой юнит для zapret, затем вернуть `ServicesMenu` |
| `hyprlogin`/greetd из старых `extras/etc` | в ветке `nix` их уже нет, экран входа — SDDM | — |

## 9. Если что-то не работает

### `home-manager-ark.service` упал при switch
Активация home-manager не должна валить систему, но если упала:
```sh
journalctl -u home-manager-ark -b --no-pager | tail -60
```
Косметические шаги (обои, userChrome, dsh) теперь обёрнуты и не прерывают
активацию; если ошибка в них — просто посмотри вывод и пришли его.
Повторный запуск без пересборки: `sudo systemctl start home-manager-ark`.

### Нет обоев
```sh
ls ~/Pictures/Wallpapers | head
cat ~/.config/quickshell/wallpaper.txt
```
Активация досыпает обои, если каталог пуст, и чинит `wallpaper.txt`, если путь
в нём не существует. Достаточно `sudo nixos-rebuild switch --flake "path:/home/ark/arch#nixos"`,
затем перезапустить `qs` (или перелогиниться).

### Нет `dsh` (кнопка DeepSeek в баре)
`dsh` нет в nixpkgs, активация ставит его через npm в `~/.local` (при наличии
сети). Если не поставилось:
```sh
npm install -g --prefix ~/.local @deepseek-ai/dsh
```
Проверка: `~/.local/bin/dsh --version`.

### yazi открывается пустым
Сначала лог:
```sh
yazi --version
tail -50 ~/.local/state/yazi/yazi.log
```
Проверка с чистым конфигом (исключаем `init.lua`/плагины):
```sh
tmp=$(mktemp -d) && YAZI_CONFIG_HOME=$tmp yazi
```
Если с чистым конфигом работает — проблема в `~/.config/yazi/init.lua` или
плагинах (они линкуются из репозитория). Пришли лог, поправим под версию yazi
из 26.11.

## 10. Откат

| Что | Как |
|---|---|
| прошлое поколение системы | `sudo nixos-rebuild switch --rollback` |
| старое поколение при загрузке | меню systemd-boot / GRUB |
| вернуть старый `/etc/nixos` | `sudo cp -a /var/backups/nixos-<дата>/. /etc/nixos/` |
| убрать симлинки home-manager | переключиться на прежнее поколение; старые файлы лежат рядом как `*.hm-bak` |
| вернуть конфиг в репозитории | `git checkout -- config/` (правки set-theme тоже там) |

## 11. Если вы ещё на 26.05

Флейк уже переведён на **26.11** (`nixos-26.11` + `home-manager/release-26.11`),
поэтому достаточно обновить flake.lock и пересобрать:

```sh
cd ~/arch
sudo nix flake update
sudo ./deploy.sh            # machine.nix НЕ перезаписывается, если уже есть
```

`stateVersion` при этом **не меняйте** — он остаётся `26.05` (это версия, с
которой ставилась система). `deploy.sh` сам сохранит это значение из
`nix/machine.nix`. После обновления `nixos-version` покажет 26.11, а
`system.stateVersion` останется 26.05 — это правильно.

Для **новой** установки 26.11: `stateVersion = "26.11"` в `nix/machine.nix`
(или дайте deploy.sh определить: он возьмёт версию из `nixos-version`).

## 12. Будущая установка с ISO (справка)

```sh
# в live-ISO: разметка (пример — весь диск), btrfs
cfdisk /dev/nvme0n1            # ESP 1G (EF00), остальное Linux (8300)
mkfs.fat -F32 /dev/nvme0n1p1
mkfs.btrfs -L nixos /dev/nvme0n1p2
mount /dev/nvme0n1p2 /mnt
btrfs subvolume create /mnt/@ /mnt/@home /mnt/@nix
umount /mnt
mount -o subvol=@,compress=zstd /dev/nvme0n1p2 /mnt
mkdir -p /mnt/{home,nix,boot}
mount -o subvol=@home,compress=zstd /dev/nvme0n1p2 /mnt/home
mount -o subvol=@nix,compress=zstd,noatime /dev/nvme0n1p2 /mnt/nix
mount /dev/nvme0n1p1 /mnt/boot

nixos-generate-config --root /mnt

# репозиторий — в /mnt/home/ark/arch (git clone или копирование)
mkdir -p /mnt/home/ark
git clone -b nix https://github.com/Ark-by/arch.git /mnt/home/ark/arch

# flake ожидает hardware-конфиг и machine.nix внутри репозитория:
cp /mnt/etc/nixos/hardware-configuration.nix /mnt/home/ark/arch/nix/
$EDITOR /mnt/home/ark/arch/nix/machine.nix   # repoDir = /home/ark/arch, stateVersion = 26.11

nixos-install --root /mnt --flake "path:/mnt/home/ark/arch#nixos" --no-root-password
nixos-enter --root /mnt -c 'passwd ark'
reboot
```

После первой загрузки `deploy.sh` уже не нужен: `machine.nix` и
`hardware-configuration.nix` лежат в репозитории. Дальше:

```sh
cd ~/arch && git add nix/hardware-configuration.nix nix/machine.nix
sudo nixos-rebuild switch --flake "path:/home/ark/arch#nixos"
```

---

## 13. Повседневные команды

Репозиторий в этом клоне — `~/dotfiles` (см. `nix/machine.nix`).

| Что | Как |
|---|---|
| Пересобрать после правки `nix/*.nix` или `config/*` | `cd ~/dotfiles && sudo nixos-rebuild switch --flake "path:$PWD#nixos"` |
| То же через `deploy.sh` | `cd ~/dotfiles && sudo ./deploy.sh` |
| Обновить nixpkgs/home-manager | `nix flake update && sudo ./deploy.sh` (flake.lock останется вашим) |
| Откатить систему | `sudo nixos-rebuild switch --rollback` (или поколение в systemd-boot) |
| Добавить пакет | `environment.systemPackages` в `nix/system.nix` (система) или `home.packages` в `nix/home.nix` (пользователь), затем пересобрать |
| Попробовать пакет без установки | `nix shell nixpkgs#имя` |
| Логи | `journalctl -b`, `journalctl --user -b`, `hyprctl configerrors` |
| Тема / обои | `set-theme dracula`, `Super+T` / `Super+W` |
| Скриншот | `Print` — весь экран (в `~/Pictures/Screenshots`, копия в буфере) |
| Перезапустить бар | `pkill qs; qs &` (из терминала) |
| DeepSeek Harness | `dsh web` или кнопка в баре |

> ⚠️ Не запускайте `sudo nixos-rebuild switch` **без** `--flake`: он возьмёт
> старый `/etc/nixos/configuration.nix` (там KDE Plasma и другая раскладка) и
> переключит систему на него. Всегда указывайте flake или используйте
> `deploy.sh`.

## Проверка перед первым `nixos-rebuild` (чек-лист)

- [ ] `nix/machine.nix`: `username`, `repoDir`, `stateVersion`, `bootLoader`
      (если `repoDir` не совпадает с реальным путём — deploy.sh сам перезапишет файл);
- [ ] клон полный: есть `config/`, `sddm/`, `extras/`, `Firefox/` (иначе flake
      соберётся без темы SDDM/userChrome, а deploy.sh предупредит);
- [ ] `nix/hardware-configuration.nix` существует (deploy.sh копирует);
- [ ] репозиторий лежит именно по пути `ark.repoDir`;
- [ ] в `/etc/nixos` остался бэкап (deploy.sh делает сам);
- [ ] если GRUB на BIOS: проверьте `firmware`/`grubDevice` в `nix/machine.nix`
      (deploy.sh определяет прошивку по `/sys/firmware/efi` и диск по `lsblk`,
      но может ошибиться); для EFI должно быть `firmware = "efi"`;
- [ ] если ESP смонтирован не в `/boot` (например `/efi`) — проверьте
      `efiMountPoint` в `nix/machine.nix` (deploy.sh подхватывает из старого
      конфига, но если там не было — поставьте руками);
- [ ] свободное место на `/nix` ≥ 10 ГБ.
