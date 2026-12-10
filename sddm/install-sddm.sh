#!/usr/bin/env bash
# =============================================================================
#  install-sddm.sh — установка темы SDDM «ark» и (опционально) переключение
#  экрана входа на SDDM.
#
#  Запускать через sudo (или из install-v2.sh, он сам вызывает через sudo):
#    sudo ./sddm/install-sddm.sh                 # только тема и конфиг
#    sudo ./sddm/install-sddm.sh --enable        # тема + включить SDDM
#    sudo ./sddm/install-sddm.sh --theme-only    # явно без переключения DM
#    sudo ./sddm/install-sddm.sh --wallpaper /path/to/image.png
#
#  Обои по умолчанию берутся из текущей темы Quickshell
#  (~/.config/quickshell/wallpaper.txt), иначе — wallhaven-x6yg5l.png из extras.
# =============================================================================
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
THEME_SRC="$SCRIPT_DIR/ark"
THEME_DST="/usr/share/sddm/themes/ark"
CONF_DST="/etc/sddm.conf.d/ark.conf"

ENABLE=0
WALLPAPER=""

info() { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ OK ]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[ERROR]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^#  \{0,1\}//'
}

while (($#)); do
    case "$1" in
        --enable)      ENABLE=1 ;;
        --theme-only)  ENABLE=0 ;;
        --wallpaper)   [[ $# -ge 2 ]] || die "--wallpaper требует путь"; WALLPAPER="$2"; shift ;;
        -h|--help)     usage; exit 0 ;;
        *)             die "Неизвестная опция: $1 (см. --help)" ;;
    esac
    shift
done

[[ "$EUID" -eq 0 ]] || die "Запускайте через sudo: sudo $0 $*"
[[ -d "$THEME_SRC" ]] || die "Нет исходников темы: $THEME_SRC"
[[ -f "$THEME_SRC/Main.qml" ]] || die "Нет $THEME_SRC/Main.qml"

# --- обои -------------------------------------------------------------------
REAL_USER="${SUDO_USER:-root}"
USER_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6 || true)"
[[ -n "$USER_HOME" ]] || USER_HOME="/root"

if [[ -z "$WALLPAPER" && -f "$USER_HOME/.config/quickshell/wallpaper.txt" ]]; then
    WALLPAPER="$(cat "$USER_HOME/.config/quickshell/wallpaper.txt" 2>/dev/null || true)"
fi
[[ -n "$WALLPAPER" && -f "$WALLPAPER" ]] || WALLPAPER="$REPO_DIR/extras/Wallpapers/wallhaven-x6yg5l.png"
[[ -f "$WALLPAPER" ]] || die "Не найден файл обоев: $WALLPAPER"

info "Обои: $WALLPAPER"
info "Тема: $THEME_SRC -> $THEME_DST"

# --- тема -------------------------------------------------------------------
install -d -m755 "$THEME_DST"
install -m644 "$THEME_SRC/Main.qml"        "$THEME_DST/Main.qml"
install -m644 "$THEME_SRC/theme.conf"      "$THEME_DST/theme.conf"
install -m644 "$THEME_SRC/metadata.desktop" "$THEME_DST/metadata.desktop"
install -m644 "$WALLPAPER"                 "$THEME_DST/background.png"
chown -R root:root "$THEME_DST"
chmod -R a+rX "$THEME_DST"
ok "Тема установлена: $THEME_DST"

# --- конфиг SDDM ------------------------------------------------------------
install -d -m755 /etc/sddm.conf.d
cat > "$CONF_DST" <<'EOF'
[Theme]
Current=ark

[General]
DisplayServer=x11
Numlock=on
EOF
ok "Конфиг установлен: $CONF_DST"

# --- переключение экрана входа ---------------------------------------------
if (( ENABLE )); then
    pacman -Q sddm >/dev/null 2>&1 || die "sddm не установлен: sudo pacman -S sddm"
    systemctl enable sddm.service
    ok "SDDM включён как экран входа"
    info "Проверить: systemctl is-enabled sddm"
else
    info "Экран входа не менялся (только тема). Включить: sudo $0 --enable"
fi
