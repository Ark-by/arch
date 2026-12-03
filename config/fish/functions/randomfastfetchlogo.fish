function randomfastfetchlogo --description 'fastfetch со случайным лого'
    set -l logos ~/.config/fastfetch/assets/logo*.png
    if test (count $logos) -gt 0
        command fastfetch --logo (random choice $logos) $argv
    else
        command fastfetch $argv
    end
end
