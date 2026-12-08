function orderfastfetchlogo --description 'fastfetch с лого по кругу'
    set -l logos (printf '%s\n' ~/.config/fastfetch/assets/logo*.png | sort -V)
    set -l n (count $logos)
    if test $n -eq 0
        command fastfetch $argv
        return
    end

    set -l state ~/.local/state/fastfetch-logo
    set -l idx 0
    if test -f $state
        set idx (string trim < $state)
        # на случай мусора в файле
        if not string match -qr '^\d+$' -- $idx
            set idx 0
        end
    end

    set idx (math "$idx % $n")
    set -l logo $logos[(math "$idx + 1")]
    echo (math "($idx + 1) % $n") > $state

    command fastfetch --logo $logo $argv
end
