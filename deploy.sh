#!/usr/bin/env bash
# =============================================================================
#  deploy.sh — переключение уже установленного NixOS на конфиг из этого
#  репозитория (ветка nix).
#
#  Что делает:
#    1. проверяет, что это NixOS и запуск от root;
#    2. делает бэкап /etc/nixos;
#    3. копирует hardware-configuration.nix в nix/;
#    4. определяет пользователя, hostname, часовой пояс, stateVersion и
#       загрузчик, пишет nix/machine.nix;
#    5. собирает и переключает систему:
#         nixos-rebuild switch --flake "path:<репозиторий>#nixos"
#
#  Запускать из корня репозитория (рядом с flake.nix), от root:
#    sudo ./deploy.sh --dry-run     # только показать, что будет записано
#    sudo ./deploy.sh               # применить
#    sudo ./deploy.sh --yes         # без вопросов
#    sudo ./deploy.sh --boot grub   # если определился не тот загрузчик
# =============================================================================
set -Eeuo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
NIX_DIR="$REPO_DIR/nix"
MACHINE_FILE="$NIX_DIR/machine.nix"
HARDWARE_SRC="/etc/nixos/hardware-configuration.nix"
HARDWARE_DST="$NIX_DIR/hardware-configuration.nix"
CONFIG_OLD="/etc/nixos/configuration.nix"

C_OK=$'\033[1;32m'; C_WARN=$'\033[1;33m'; C_ERR=$'\033[1;31m'
C_HDR=$'\033[1;36m'; C_OFF=$'\033[0m'

say()  { printf '\n%s▶ %s%s\n' "$C_HDR" "$*" "$C_OFF"; }
ok()   { printf '%s  ✔ %s%s\n' "$C_OK" "$*" "$C_OFF"; }
warn() { printf '%s  ! %s%s\n' "$C_WARN" "$*" "$C_OFF"; }
die()  { printf '\n%s✘ %s%s\n' "$C_ERR" "$*" "$C_OFF" >&2; exit 1; }

# ── аргументы ────────────────────────────────────────────────────────────────
DO_FORCE=0
DRY_RUN=0
ASSUME_YES=0

USER_NAME=""
BOOT=""
HOSTNAME_ARG=""
TZ_ARG=""
RUSTDESK=1
RUSTDESK_EXPLICIT=0
RUSTDESK_SERVICE=0
RUSTDESK_SERVICE_EXPLICIT=0

usage() {
    cat <<'USAGE'
deploy.sh — переключить уже установленный NixOS на конфиг из этого репозитория.

Запускать из корня репозитория (рядом с flake.nix), от root:
  sudo ./deploy.sh --dry-run     показать, что будет записано, ничего не меняя
  sudo ./deploy.sh               применить (бэкап + machine.nix + rebuild)
  sudo ./deploy.sh --yes         без вопросов
  sudo ./deploy.sh --force       перезаписать nix/machine.nix
  sudo ./deploy.sh --boot grub   если загрузчик определился неверно
  sudo ./deploy.sh --user ark    если пользователь определился неверно
  sudo ./deploy.sh --hostname X  имя хоста
  sudo ./deploy.sh --tz ZONE     часовой пояс (Europe/Samara)
  sudo ./deploy.sh --no-rustdesk           не ставить RustDesk (включает --force)
  sudo ./deploy.sh --rustdesk-service      включить rustdesk.service (включает --force)
  sudo ./deploy.sh --no-rustdesk-service   выключить rustdesk.service (включает --force)
  sudo ./deploy.sh --help        эта справка

При --force переключатели RustDesk (enableRustdesk/enableRustdeskService)
сохраняются из старого machine.nix, если не заданы флагами.

Без TTY (например, `sudo ./deploy.sh </dev/null`) подтверждение не спрашивается —
сборка запускается сразу.
USAGE
}

while (($#)); do
    case "$1" in
        --user)     [[ $# -ge 2 ]] || die "--user требует имя"; USER_NAME="$2"; shift ;;
        --boot)     [[ $# -ge 2 ]] || die "--boot требует systemd-boot|grub"; BOOT="$2"; shift ;;
        --hostname) [[ $# -ge 2 ]] || die "--hostname требует имя"; HOSTNAME_ARG="$2"; shift ;;
        --tz)       [[ $# -ge 2 ]] || die "--tz требует зону"; TZ_ARG="$2"; shift ;;
        --no-rustdesk) RUSTDESK=0; RUSTDESK_EXPLICIT=1; DO_FORCE=1 ;;
        --rustdesk-service) RUSTDESK_SERVICE=1; RUSTDESK_SERVICE_EXPLICIT=1; DO_FORCE=1 ;;
        --no-rustdesk-service) RUSTDESK_SERVICE=0; RUSTDESK_SERVICE_EXPLICIT=1; DO_FORCE=1 ;;
        --force)    DO_FORCE=1 ;;
        --dry-run)  DRY_RUN=1 ;;
        --yes)      ASSUME_YES=1 ;;
        -h|--help)  usage; exit 0 ;;
        *)          die "Неизвестная опция: $1 (см. --help)" ;;
    esac
    shift
done

# ── проверки окружения ───────────────────────────────────────────────────────
[[ "$EUID" -eq 0 ]] || die "Нужен root: sudo $0"
command -v nixos-version >/dev/null 2>&1 || die "Это не NixOS (нет nixos-version)"
[[ "$(uname -m)" = "x86_64" ]] || die "Ожидается x86_64, а тут $(uname -m)"
[[ -f "$REPO_DIR/flake.nix" ]] || die "Рядом со скриптом нет flake.nix — запускайте из корня репозитория"
[[ -d "$NIX_DIR" ]] || die "Нет каталога nix/ рядом со скриптом"

# Ветка nix должна содержать данные, на которые ссылается flake.
missing_data=0
for d in config sddm extras; do
    if [[ ! -d "$REPO_DIR/$d" ]]; then
        warn "в репозитории нет каталога $d/ — это неполный клон ветки nix"
        missing_data=1
    fi
done
if [[ ! -d "$REPO_DIR/Firefox" ]]; then
    warn "в репозитории нет Firefox/ — userChrome и политики Firefox будут пропущены"
fi
if (( missing_data )); then
    die "скопируйте полное содержимое ветки nix (config/, sddm/, extras/, Firefox/) и повторите"
fi
if [[ ! -f "$REPO_DIR/sddm/ark/Main.qml" ]]; then
    die "нет sddm/ark/Main.qml — тема SDDM не соберётся, экран входа будет пустым. Обновите репозиторий (git pull) и повторите"
fi

say "Система"
printf '  %s\n' "$(nixos-version)"
printf '  ядро: %s\n' "$(uname -r)"

# Место на /nix: rustdesk/zed/firefox тяжёлые, первый rebuild большой.
avail_kb="$(df -Pk /nix 2>/dev/null | awk 'NR==2 {print $4}' || true)"
if [[ -n "${avail_kb:-}" ]] && (( avail_kb < 10 * 1024 * 1024 )); then
    warn "на /nix свободно $((avail_kb / 1024 / 1024)) ГБ — мало, первый rebuild может не влезть"
fi
# ── бэкап /etc/nixos ─────────────────────────────────────────────────────────
BK="/var/backups/nixos-$(date +%F_%H%M%S)"
if (( DRY_RUN )); then
    say "Бэкап /etc/nixos"
    printf '  (dry-run) будет создан %s\n' "$BK"
else
    say "Бэкап /etc/nixos"
    mkdir -p "$BK"
    if [[ -d /etc/nixos ]]; then
        cp -a /etc/nixos/. "$BK/" || die "не удалось создать бэкап /etc/nixos в $BK"
        ok "$BK"
    else
        warn "/etc/nixos отсутствует — бэкапить нечего"
    fi
fi

# ── пользователь ─────────────────────────────────────────────────────────────
if [[ -z "$USER_NAME" ]]; then
    USER_NAME="${SUDO_USER:-}"
    if [[ -z "$USER_NAME" || "$USER_NAME" = "root" ]]; then
        die "не удалось определить пользователя (SUDO_USER пуст). Запустите через sudo из сессии пользователя или укажите --user <имя>"
    fi
fi
id "$USER_NAME" >/dev/null 2>&1 || warn "пользователя $USER_NAME ещё нет — модуль users создаст его"
USER_HOME="$(getent passwd "$USER_NAME" | cut -d: -f6 || true)"
[[ -n "$USER_HOME" ]] || USER_HOME="/home/$USER_NAME"

case "$REPO_DIR" in
    "$USER_HOME"/*) ;;
    *)
        warn "репозиторий лежит вне $USER_HOME ($REPO_DIR)."
        warn "Симлинки home-manager будут указывать туда, и пользователь должен"
        warn "иметь к этому пути доступ. Лучше перенести клон в $USER_HOME."
        ;;
esac

# ── hostname / TZ / stateVersion / загрузчик ─────────────────────────────────
DETECTED_HOST="${HOSTNAME_ARG:-$(hostname -s 2>/dev/null || echo nixos)}"

DETECTED_TZ="${TZ_ARG:-}"
if [[ -z "$DETECTED_TZ" ]]; then
    DETECTED_TZ="$(timedatectl show -p Timezone --value 2>/dev/null || true)"
fi
[[ -n "$DETECTED_TZ" ]] || DETECTED_TZ="Europe/Samara"

DETECTED_STATE=""
if [[ -f "$CONFIG_OLD" ]]; then
    DETECTED_STATE="$(grep -oP 'system\.stateVersion\s*=\s*"\K[0-9]+\.[0-9]+' "$CONFIG_OLD" 2>/dev/null | head -n1 || true)"
fi
if [[ -z "$DETECTED_STATE" && -f "$MACHINE_FILE" ]]; then
    DETECTED_STATE="$(grep -oP 'stateVersion\s*=\s*"\K[0-9]+\.[0-9]+' "$MACHINE_FILE" 2>/dev/null | head -n1 || true)"
fi
if [[ -z "$DETECTED_STATE" ]]; then
    DETECTED_STATE="$(nixos-version 2>/dev/null | grep -oP '^\K[0-9]+\.[0-9]+' || true)"
fi
[[ -n "$DETECTED_STATE" ]] || DETECTED_STATE="26.11"

DETECTED_BOOT="${BOOT:-}"
if [[ -z "$DETECTED_BOOT" ]]; then
    if [[ -f "$CONFIG_OLD" ]] && grep -qE 'boot\.loader\.grub\.enable\s*=\s*true' "$CONFIG_OLD"; then
        DETECTED_BOOT="grub"
    elif [[ -f /boot/grub/grub.cfg ]]; then
        DETECTED_BOOT="grub"
    elif [[ -d /boot/loader/entries ]] || [[ -f /boot/loader/loader.conf ]] || bootctl is-installed >/dev/null 2>&1; then
        DETECTED_BOOT="systemd-boot"
    elif [[ -f "$CONFIG_OLD" ]]; then
        DETECTED_BOOT="systemd-boot"
        warn "в старом конфиге не нашёл явного выбора загрузчика — предполагаю systemd-boot"
    else
        die "не могу определить загрузчик: нет $CONFIG_OLD и признаков systemd-boot/GRUB. Укажите --boot systemd-boot или --boot grub"
    fi
fi
case "$DETECTED_BOOT" in
    systemd-boot|grub) ;;
    *) die "--boot: ожидается systemd-boot или grub, а не '$DETECTED_BOOT'" ;;
esac

DETECTED_EFI="/boot"
if [[ -f "$CONFIG_OLD" ]]; then
    efi_from_old="$(grep -oP 'efiSysMountPoint\s*=\s*"\K[^"]+' "$CONFIG_OLD" 2>/dev/null | head -n1 || true)"
    if [[ -n "$efi_from_old" ]]; then
        DETECTED_EFI="$efi_from_old"
    fi
fi

# Прошивка: EFI или BIOS (влияет только на GRUB).
DETECTED_FW="efi"
if [[ ! -d /sys/firmware/efi ]]; then
    DETECTED_FW="bios"
fi

DETECTED_GRUBDEV=""
if [[ "$DETECTED_BOOT" = "grub" && "$DETECTED_FW" = "bios" ]]; then
    root_src="$(findmnt -no SOURCE / 2>/dev/null | head -n1 || true)"
    if [[ -n "$root_src" ]]; then
        parent_disk="$(lsblk -no PKNAME "$root_src" 2>/dev/null | head -n1 || true)"
        if [[ -n "$parent_disk" ]]; then
            DETECTED_GRUBDEV="/dev/$parent_disk"
        fi
    fi
    if [[ -z "$DETECTED_GRUBDEV" ]]; then
        warn "BIOS + GRUB: не смог определить диск — впишите ark.grubDevice в nix/machine.nix"
    fi
fi

# Сохраняем пользовательские переключатели RustDesk из старого machine.nix,
# чтобы --force их не сбросил.
OLD_RUSTDESK=""
OLD_RUSTDESK_SERVICE=""
if [[ -f "$MACHINE_FILE" ]]; then
    OLD_RUSTDESK="$(grep -oP 'enableRustdesk\s*=\s*\K(true|false)' "$MACHINE_FILE" 2>/dev/null | head -n1 || true)"
    OLD_RUSTDESK_SERVICE="$(grep -oP 'enableRustdeskService\s*=\s*\K(true|false)' "$MACHINE_FILE" 2>/dev/null | head -n1 || true)"
fi
if (( ! RUSTDESK_EXPLICIT )) && [[ -n "$OLD_RUSTDESK" ]]; then
    if [[ "$OLD_RUSTDESK" = "true" ]]; then RUSTDESK=1; else RUSTDESK=0; fi
fi
if (( ! RUSTDESK_SERVICE_EXPLICIT )) && [[ -n "$OLD_RUSTDESK_SERVICE" ]]; then
    if [[ "$OLD_RUSTDESK_SERVICE" = "true" ]]; then RUSTDESK_SERVICE=1; else RUSTDESK_SERVICE=0; fi
fi

# RustDesk собирается локально и заметно удлиняет первый rebuild — спрашиваем.
if (( RUSTDESK )) && (( ! RUSTDESK_EXPLICIT )) && (( ! ASSUME_YES )) && [[ -t 0 ]]; then
    read -r -p "Ставить RustDesk? Сборка локально, 10–20 минут [Y/n] " rustdesk_reply || true
    if [[ "${rustdesk_reply:-}" =~ ^[Nn]$ ]]; then
        RUSTDESK=0
        RUSTDESK_EXPLICIT=1
    fi
fi

say "Определено"
printf '  пользователь: %s (%s)\n' "$USER_NAME" "$USER_HOME"
printf '  репозиторий:  %s\n' "$REPO_DIR"
printf '  hostname:     %s\n' "$DETECTED_HOST"
printf '  часовой пояс: %s\n' "$DETECTED_TZ"
printf '  stateVersion: %s\n' "$DETECTED_STATE"
printf '  загрузчик:    %s\n' "$DETECTED_BOOT"
printf '  прошивка:     %s\n' "$DETECTED_FW"
printf '  EFI-раздел:   %s\n' "$DETECTED_EFI"
if [[ -n "$DETECTED_GRUBDEV" ]]; then
    printf '  GRUB-диск:    %s\n' "$DETECTED_GRUBDEV"
fi
printf '  rustdesk:     %s\n' "$([[ "$RUSTDESK" -eq 1 ]] && echo on || echo off)"
printf '  rustdesk.svc: %s\n' "$([[ "$RUSTDESK_SERVICE" -eq 1 ]] && echo on || echo off)"

if [[ "$DETECTED_STATE" != "26.11" ]]; then
    warn "stateVersion=$DETECTED_STATE (не 26.11) — это нормально, если система"
    warn "ставилась на 26.05 и теперь обновляется до 26.11. Для новой установки"
    warn "26.11 укажите stateVersion = \"26.11\" в nix/machine.nix."
fi

# ── hardware-configuration.nix ───────────────────────────────────────────────
say "Аппаратный конфиг"
if [[ -f "$HARDWARE_SRC" ]]; then
    if (( DRY_RUN )); then
        printf '  (dry-run) %s -> %s\n' "$HARDWARE_SRC" "$HARDWARE_DST"
    else
        if [[ -f "$HARDWARE_DST" ]]; then
            cp -a "$HARDWARE_DST" "$HARDWARE_DST.bak-$(date +%Y%m%d-%H%M%S)"
        fi
        cp -a "$HARDWARE_SRC" "$HARDWARE_DST"
        ok "скопирован $HARDWARE_DST"
    fi
else
    die "нет $HARDWARE_SRC — без hardware-configuration.nix собрать систему нельзя. Скопируйте его в $HARDWARE_DST вручную и повторите"
fi

# ── machine.nix ──────────────────────────────────────────────────────────────
say "nix/machine.nix"
if [[ -f "$MACHINE_FILE" ]]; then
    old_repo="$(grep -oP 'repoDir\s*=\s*"\K[^"]+' "$MACHINE_FILE" 2>/dev/null | head -n1 || true)"
    if [[ -n "$old_repo" && "$old_repo" != "$REPO_DIR" ]]; then
        warn "в machine.nix repoDir=$old_repo, а репозиторий сейчас $REPO_DIR"
        warn "перезапишу nix/machine.nix с правильным путём (иначе симлинки ~/.config битые)"
        DO_FORCE=1
    fi
fi
MACHINE_CONTENT="$(cat <<EOF
# ─────────────────────────────────────────────────────────────────────────────
#  Сгенерировано deploy.sh $(date '+%F %H:%M'). Правки не потеряются:
#  перезапись — только с --force.
# ─────────────────────────────────────────────────────────────────────────────
{ ... }:
{
  ark = {
    username = "$USER_NAME";
    repoDir = "$REPO_DIR";

    hostName = "$DETECTED_HOST";
    timeZone = "$DETECTED_TZ";

    # Версия, с которой система ВПЕРВЫЕ установлена (26.05 при обновлении
    # с 26.05; 26.11 для новой установки). Менять после установки нельзя.
    stateVersion = "$DETECTED_STATE";

    bootLoader = "$DETECTED_BOOT";
    efiMountPoint = "$DETECTED_EFI";
    firmware = "$DETECTED_FW";
    grubDevice = "$DETECTED_GRUBDEV";

    # RustDesk: сборка локальная, выключить --no-rustdesk.
    enableRustdesk = $([[ "$RUSTDESK" -eq 1 ]] && echo true || echo false);
    # Доступ без входа в систему (rustdesk.service): --rustdesk-service.
    enableRustdeskService = $([[ "$RUSTDESK_SERVICE" -eq 1 ]] && echo true || echo false);
  };
}
EOF
)"

if (( DRY_RUN )); then
    printf '%s\n' "$MACHINE_CONTENT"
elif [[ -f "$MACHINE_FILE" && "$DO_FORCE" -eq 0 ]]; then
    warn "$MACHINE_FILE уже есть — оставляю как есть (перезаписать: --force)"
    if (( RUSTDESK_EXPLICIT || RUSTDESK_SERVICE_EXPLICIT )); then
        warn "флаги RustDesk применятся только с --force — сейчас файл не перезаписывается"
    fi
    printf '  текущие значения:\n'
    sed 's/^/    /' "$MACHINE_FILE"
else
    printf '%s\n' "$MACHINE_CONTENT" >"$MACHINE_FILE"
    ok "записан $MACHINE_FILE"
fi

if (( DRY_RUN )); then
    say "Дальше было бы"
    printf '  NIX_CONFIG="experimental-features = nix-command flakes" \\\n'
    printf '    nixos-rebuild switch --flake "path:%s#nixos"\n' "$REPO_DIR"
    echo
    ok "dry-run: ничего не изменено"
    exit 0
fi

confirm() {
    if (( ASSUME_YES )); then
        return 0
    fi
    [[ -t 0 ]] || return 0
    local reply
    read -r -p "$1 [y/N] " reply
    [[ "$reply" =~ ^[Yy]$ ]]
}

confirm "Собрать и переключить систему сейчас?" || { warn "Отменено. Разметка и machine.nix уже готовы."; exit 0; }

# ── сборка ───────────────────────────────────────────────────────────────────
say "nixos-rebuild switch"
export NIX_CONFIG="experimental-features = nix-command flakes"
if nixos-rebuild switch --flake "path:${REPO_DIR}#nixos"; then
    ok "система переключена"
    # nixos-rebuild от root создаёт flake.lock; machine.nix/hardware пишет сам
    # скрипт. Возвращаем их пользователю, чтобы git не ругался.
    for f in "$REPO_DIR/flake.lock" "$MACHINE_FILE" "$HARDWARE_DST"; do
        if [[ -f "$f" ]]; then
            chown "$USER_NAME":"$(id -gn "$USER_NAME" 2>/dev/null || echo "$USER_NAME")" "$f" 2>/dev/null || true
        fi
    done
else
    die "nixos-rebuild упал — смотрите вывод выше. Старая система не тронута (поколение можно выбрать в systemd-boot)."
fi

# ── что дальше ───────────────────────────────────────────────────────────────
say "Готово"
cat <<NEXT
  ВАЖНО: /etc/nixos/configuration.nix больше не участвует в сборке — теперь
  источник истины это nix/ в репозитории. Если в старом конфиге были важные
  вещи (доп. пользователи, принтеры, docker, свои пакеты) — перенесите их в
  nix/system.nix. Бэкап старого /etc/nixos: ${BK}

  1. Перезагрузитесь:            sudo reboot
  2. На экране SDDM выберите сессию Hyprland и войдите.
  3. Проверка в терминале:
       qs --version          # панель Quickshell
       hyprctl version       # Hyprland 0.57.x (Lua-конфиг)
       set-theme dracula     # переключение темы (файлы в ${REPO_DIR}/config)
       fastfetch
  4. DeepSeek Harness (кнопка в баре):
       npm config set prefix ~/.local
       npm install -g @deepseek-ai/dsh
       dsh web
  5. RustDesk: первый вход нужен для группы input; для доступа без входа —
       настройте сервис вручную (см. nix/README.md).
  6. Откат:
       sudo nixos-rebuild switch --rollback
     или старое поколение в меню systemd-boot.
NEXT
