# ~/.config/fish/config.fish — окружение ark

if status is-interactive
    set -g fish_greeting ""
    if type -q randomfastfetchlogo
        randomfastfetchlogo
    end
end

# if status is-interactive
#     set -g fish_greeting ""
#     if type -q orderfastfetchlogo
#         orderfastfetchlogo
#     end
# end

# редактор для терминальных программ; Super+Z в Hyprland запускает ttt
set -gx EDITOR micro
set -gx VISUAL micro
set -gx PAGER less
set -gx LESS "-R"

# локальные бинарники первыми в PATH (set-theme, wallhaven-list.sh)
fish_add_path --move --prepend "$HOME/.local/bin"
