#!/usr/bin/env bash
# link-dotfiles.sh — «живые» симлинки из репозитория в ~/.config:
#   ~/.config/<app> -> <repo>/config/<app>
# После этого правки идут прямо в репозиторий, а set-theme пишет туда же.
#
#   bash link-dotfiles.sh            # разложить симлинки (с бэкапом)
#   bash link-dotfiles.sh --dry-run  # только показать, что будет сделано
#
# Бэкапы существующих конфигов: ~/.config/.dotfiles-backup/<дата>/...
set -Eeuo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SRC="$REPO_DIR/config"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_ROOT="$CFG/.dotfiles-backup"
DRY_RUN=0

for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        -h|--help) echo "usage: $0 [--dry-run]"; exit 0 ;;
        *) echo "link-dotfiles: неизвестный аргумент: $arg" >&2; exit 2 ;;
    esac
done

[[ -d "$SRC" ]] || { echo "link-dotfiles: нет $SRC" >&2; exit 1; }

# каталоги, которые линкуем целиком
DIRS=(fastfetch kitty yazi zed themes quickshell hypr ly xdg-desktop-portal-termfilechooser xdg-desktop-portal)

# fish линкуем по частям: fish_variables и прочий runtime остаются в ~/.config/fish
FISH_ITEMS=(config.fish functions conf.d)

link_item() {
    local rel="$1"
    local src="$SRC/$rel"
    local dst="$CFG/$rel"
    local stamp backup

    [[ -e "$src" ]] || { echo "  пропуск: нет $src" >&2; return 0; }

    if [[ -L "$dst" && "$(readlink -f -- "$dst")" == "$(readlink -f -- "$src")" ]]; then
        echo "  ok:     $dst"
        return 0
    fi

    if [[ -e "$dst" || -L "$dst" ]]; then
        stamp="$(date +%Y%m%d-%H%M%S)"
        backup="$BACKUP_ROOT/$stamp/$rel"
        if (( DRY_RUN )); then
            echo "  backup: $dst -> $backup"
        else
            mkdir -p -- "$(dirname -- "$backup")"
            mv -- "$dst" "$backup"
            echo "  backup: $dst -> $backup"
        fi
    fi

    if (( DRY_RUN )); then
        echo "  link:   $dst -> $src"
    else
        mkdir -p -- "$(dirname -- "$dst")"
        ln -sfn -- "$src" "$dst"
        echo "  link:   $dst -> $src"
    fi
}

if (( DRY_RUN )); then
    echo "DRY-RUN: ничего не меняю"
fi
echo "репозиторий: $REPO_DIR"
echo "конфиг:      $CFG"

for name in "${DIRS[@]}"; do
    link_item "$name"
done

if (( ! DRY_RUN )); then
    mkdir -p -- "$CFG/fish"
fi
for item in "${FISH_ITEMS[@]}"; do
    link_item "fish/$item"
done

echo "готово. Бэкапы: $BACKUP_ROOT"
