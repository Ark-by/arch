# ~/.config/fish/conf.d/ark-theme.fish
# Генерируется `set-theme` из палитры «Tokyo Night».
# Применяется в новых сессиях fish (открой новый терминал).

# --- Основные цвета ---
set -g fish_color_normal '#c0caf5'
set -g fish_color_command '#7aa2f7'
set -g fish_color_param '#a9b1d6'
set -g fish_color_comment '#565f89'
set -g fish_color_error '#f7768e'
set -g fish_color_escape '#7dcfff'
set -g fish_color_operator '#89ddff'
set -g fish_color_quote '#9ece6a'
set -g fish_color_redirection '#bb9af7'
set -g fish_color_end '#89ddff'
set -g fish_color_valid_path --underline

# --- Подсказки и выделение ---
set -g fish_color_autosuggestion '#565f89'
set -g fish_color_selection --background='#292e42'
set -g fish_color_search_match --background='#e0af68'
set -g fish_color_history_current --bold

# --- Промпт ---
set -g fish_color_cwd '#7aa2f7'
set -g fish_color_user '#9ece6a'
set -g fish_color_host '#bb9af7'
set -g fish_color_host_remote '#bb9af7'
set -g fish_color_cancel '#f7768e'

# --- Pager (автодополнение) ---
set -g fish_pager_color_completion '#c0caf5'
set -g fish_pager_color_description '#6a7196'
set -g fish_pager_color_prefix '#7aa2f7' --bold
set -g fish_pager_color_progress '#565f89'
set -g fish_pager_color_selected_background --background='#292e42'
set -g fish_pager_color_selected_description '#c0caf5'
