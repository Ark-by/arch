# ─────────────────────────────────────────────────────────────────────────────
#  Пользовательский слой (home-manager) для ark.
#
#  Идея та же, что у link-dotfiles.sh на Arch: конфиги не копируются в store,
#  а линкуются «живыми» симлинками на этот репозиторий
#  (config.lib.file.mkOutOfStoreSymlink). Поэтому:
#    • set-theme пишет прямо в репозиторий, темы переключаются как раньше;
#    • правки в ~/.config/hypr/hyprland.lua сразу видны Hyprland;
#    • nixos-rebuild не перетирает конфиги.
#
#  Скрипты (~/.local/bin) и chrome-файлы Firefox — обычные копии из store:
#  их содержимое меняется только вместе с репозиторием.
# ─────────────────────────────────────────────────────────────────────────────
{
  config,
  lib,
  pkgs,
  username,
  repoDir,
  stateVersion,
  ...
}:
let
  cfgDir = "${repoDir}/config";
  outOfStore = config.lib.file.mkOutOfStoreSymlink;

  # Каталоги ~/.config/<name> -> <repo>/config/<name>
  configDirs = [
    "fastfetch"
    "hypr"
    "kitty"
    "quickshell"
    "themes"
    "yazi"
    "zed"
  ];

  # fish линкуем по частям: fish_variables и runtime-мусор остаются рядом.
  fishItems = [
    "config.fish"
    "functions"
    "conf.d"
  ];
in
{
  home.username = username;
  home.homeDirectory = "/home/${username}";
  home.stateVersion = stateVersion;

  xdg.enable = true;
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
  };

  home.packages = with pkgs; [
    # приложения и утилиты пользователя
    kitty
    yazi
    zed-editor
    quickshell
    dunst
    fastfetch
    playerctl
    brightnessctl
    wl-clipboard
    cliphist
    grim
    slurp
    imagemagick
    micro
    less

    # CLI
    gh
    jq
    curl
    wget
    file
    which
    unzip
    _7zz
    libnotify
    glib
    pciutils
    usbutils
    procps
    nodejs

    # polkit-агент (юнит объявлен ниже)
    hyprpolkitagent

    # песочница для extras/local-bin/isolate
    bubblewrap
  ];

  programs.git = {
    enable = true;
    settings = {
      user.name = "Ark-by";
      user.email = "mihamihajlov0@gmail.com";
      init.defaultBranch = "nix";
      pull.rebase = true;
    };
  };

  # npm-скрипты (dsh) запускаются через `#!/usr/bin/env node` — node должен быть
  # в PATH активационного скрипта (там по умолчанию только coreutils).
  home.extraActivationPath = [ pkgs.nodejs ];

  # ── конфиги репозитория ───────────────────────────────────────────────────
  # Каталоги config/ и элементы fish — через xdg.configFile, чтобы всё
  # пользовательское было в одном месте. Это те же живые симлинки на репозиторий.
  xdg.configFile = lib.mkMerge [
    (lib.listToAttrs (
      map (name: lib.nameValuePair name { source = outOfStore "${cfgDir}/${name}"; }) configDirs
    ))

    (lib.listToAttrs (
      map (item: lib.nameValuePair "fish/${item}" { source = outOfStore "${cfgDir}/fish/${item}"; }) fishItems
    ))

    {
      # termfilechooser: конфиг генерируем сами, потому что в нём нужны
      # абсолютные пути store-пакетов, а файл из репозитория рассчитан на Arch.
      "xdg-desktop-portal-termfilechooser/config".text = ''
        [filechooser]
        cmd=${config.home.homeDirectory}/.local/bin/yazi-wrapper.sh
        default_dir=$HOME
        env=TERMCMD=${pkgs.kitty}/bin/kitty
        env=PATH=${config.home.homeDirectory}/.local/bin:/etc/profiles/per-user/${username}/bin:/run/current-system/sw/bin:/run/wrappers/bin
        open_mode=suggested
        save_mode=suggested
      '';

      # RustDesk, запущенный из терминала, приходит в портал с пустым app_id:
      # luminous показывает "Allow '' to make remote?" на каждое подключение,
      # причём "Always allow" недоступен (id_valid=false). Для домашней машины
      # с одним экраном отключаем этот запрос.
      "xdg-desktop-portal-luminous/config.toml".text = ''
        remote_permission_check = false
      '';
    }
  ];

  # Скрипты — копии в store, меняются только вместе с репозиторием.
  home.file = {
    # set-theme, wallhaven-list.sh, yt — как extras/local-bin на Arch.
    ".local/bin/set-theme" = {
      source = ../extras/local-bin/set-theme;
      executable = true;
    };
    # Print в Hyprland (config/hypr/keybinds.lua) вызывает этот скрипт.
    ".local/bin/screenshot" = {
      source = ../extras/local-bin/screenshot;
      executable = true;
    };
    # Полная изоляция: bubblewrap, приватный HOME, без сети по умолчанию.
    ".local/bin/isolate" = {
      source = ../extras/local-bin/isolate;
      executable = true;
    };
    ".local/bin/wallhaven-list.sh" = {
      source = ../extras/local-bin/wallhaven-list.sh;
      executable = true;
    };
    ".local/bin/yt" = {
      source = ../extras/local-bin/yt;
      executable = true;
    };

    # Обёртка для xdg-desktop-portal-termfilechooser (выбор файлов в yazi).
    ".local/bin/yazi-wrapper.sh" = {
      source = ../config/xdg-desktop-portal-termfilechooser/yazi-wrapper.sh;
      executable = true;
    };
  };

  # ── polkit-агент ──────────────────────────────────────────────────────────
  # hyprland.lua на старте делает `systemctl --user start hyprpolkitagent`
  # (ветка с /usr/lib/... на NixOS не нужна). Юнит — здесь.
  systemd.user.services.hyprpolkitagent = {
    Unit = {
      Description = "Hyprland polkit authentication agent";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      # В hyprpolkitagent 0.1.3 бинарник ставится в libexec, а не в bin.
      ExecStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
      Restart = "on-failure";
      RestartSec = 3;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # ── разовые действия при активации ────────────────────────────────────────
  home.activation = {
    # Проверка, что repoDir реальный: иначе все симлинки в ~/.config битые.
    arkCheckRepo = lib.hm.dag.entryBefore [ "writeBoundary" ] ''
      if [ ! -d "${cfgDir}" ]; then
        echo "Ark: каталог ${cfgDir} не найден." >&2
        echo "Ark: проверь ark.repoDir в nix/machine.nix (сейчас ${repoDir})." >&2
      fi
    '';

    # Обои: на Arch их раскладывал install-v2.sh в ~/Pictures/Wallpapers.
    # Копируем, если каталога нет или он пуст (чтобы досыпать после обновления
    # репозитория); дальше каталог принадлежит тебе.
    arkWallpapers = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      (
      set +e
      wp_dir="$HOME/Pictures/Wallpapers"
      if [ ! -d "$wp_dir" ] || [ -z "$(ls -A "$wp_dir" 2>/dev/null)" ]; then
        if [ ! -d "${repoDir}/extras/Wallpapers" ]; then
          echo "Ark: нет ${repoDir}/extras/Wallpapers — обои не скопированы" >&2
        else
          echo "Ark: раскладываю обои в $wp_dir"
          run mkdir -p "$wp_dir"
          run cp -a "${repoDir}/extras/Wallpapers/." "$wp_dir/"
        fi
      fi

      # wallpapers.txt в репозитории содержит /home/ark/... — если путь не
      # существует или файла нет, подставляем первый попавшийся файл.
      wfile="$HOME/.config/quickshell/wallpaper.txt"
      cur=""
      if [ -f "$wfile" ]; then
        cur="$(tr -d '\r\n' < "$wfile")"
      fi
      if [ -z "$cur" ] || [ ! -f "$cur" ]; then
        new="$(find "$wp_dir" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -print -quit 2>/dev/null || true)"
        if [ -n "$new" ]; then
          if [[ -v DRY_RUN ]]; then
            echo "Ark: (dry-run) wallpaper.txt -> $new"
          else
            printf '%s' "$new" > "$wfile"
            echo "Ark: обои по умолчанию -> $new"
          fi
        else
          echo "Ark: в $wp_dir нет картинок — обои не выбраны" >&2
        fi
      fi
      ) || echo "Ark: шаг с обоями не удался (не критично)" >&2
    '';

    # DeepSeek Harness (dsh) в nixpkgs нет — ставим в ~/.local через npm.
    # Нативный аддон dsh не распознаёт Node, собранный nixpkgs
    # (node-addon-require-builtin: Unsupported/no-getter), поэтому и установка,
    # и запуск идут через ОФИЦИАЛЬНЫЙ Node с nodejs.org
    # (nix/pkgs/node-official.nix). Обёртка переживает переустановку пакета.
    arkDsh = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      (
      set +e
      dsh_lib="$HOME/.local/lib/node_modules/@deepseek-ai/dsh/lib/bin.js"
      dsh_bin="$HOME/.local/bin/dsh"
      node_bin="${pkgs.node-official}/bin/node"
      npm_cli="${pkgs.node-official}/lib/node_modules/npm/bin/npm-cli.js"

      if [ ! -f "$dsh_lib" ]; then
        if [ -f "$npm_cli" ]; then
          echo "Ark: ставлю dsh в ~/.local (npm, официальный Node)"
          run "$node_bin" "$npm_cli" install -g --prefix "$HOME/.local" @deepseek-ai/dsh \
            || echo "Ark: dsh не установился (нет сети?) — повтори: $node_bin $npm_cli install -g --prefix ~/.local @deepseek-ai/dsh" >&2
        else
          echo "Ark: официальный npm не найден — dsh не установлен" >&2
        fi
      fi

      # Пересоздаём обёртку при каждой активации: в ней зашит store-путь
      # node-official, а он меняется при обновлении пакета. Со старой
      # проверкой `grep node-official` обёртка осталась бы указывать на
      # прежний путь и сломалась бы после nix-collect-garbage.
      if [ -f "$dsh_lib" ]; then
        run mkdir -p "$HOME/.local/bin"
        if [ -L "$dsh_bin" ]; then
          # npm ставит симлинк на lib/bin.js — его нельзя перезаписывать cat'ом
          run rm -f "$dsh_bin"
        fi
        printf '%s\n' '#!/bin/sh' \
          "exec $node_bin \"\$HOME/.local/lib/node_modules/@deepseek-ai/dsh/lib/bin.js\" \"\$@\"" \
          > "$dsh_bin"
        run chmod +x "$dsh_bin"
        echo "Ark: dsh -> официальный Node (обход Nix-Node)"
      fi
      ) || echo "Ark: шаг dsh не удался (не критично)" >&2
    '';

    # Firefox: userChrome.css/userContent.css (+ всё, что лежит в Firefox/chrome)
    # и преф, включающий их. Кладём в профиль по умолчанию и в отдельный
    # профиль YouTube-плеера (yt-player), если он уже создан.
    arkFirefoxChrome = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      (
      set +e
      copy_chrome() {
        pd="$1"
        if [ ! -d "$pd" ]; then
          return 0
        fi
        if [ ! -d "${repoDir}/Firefox/chrome" ]; then
          echo "Ark: нет ${repoDir}/Firefox/chrome — пропускаю userChrome" >&2
          return 0
        fi
        echo "Ark: chrome Firefox -> $pd/chrome"
        run mkdir -p "$pd/chrome"
        run cp -a "${repoDir}/Firefox/chrome/." "$pd/chrome/"
        run touch "$pd/user.js"
        if ! grep -q 'legacyUserProfileCustomizations' "$pd/user.js"; then
          if [[ -v DRY_RUN ]]; then
            echo "Ark: (dry-run) добавил бы преф в $pd/user.js"
          else
            printf '%s\n' 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);' >> "$pd/user.js"
          fi
        fi
      }

      # Firefox 14x+ (в 26.11 — 162) хранит профиль в ~/.config/mozilla/firefox,
      # более старые сборки — в ~/.mozilla/firefox. Проверяем оба каталога,
      # иначе на NixOS userChrome.css молча не применяется.
      found_profile=0
      for ff_root in "$HOME/.mozilla/firefox" "$HOME/.config/mozilla/firefox"; do
        profile=""
        if [ -f "$ff_root/profiles.ini" ]; then
          # без head: pipefail + head = SIGPIPE у sed и падение активации
          raw="$(sed -n 's/^Default=//p' "$ff_root/profiles.ini" | sed -n '1p')"
          case "$raw" in
            # современный формат: Default=Profiles/xxxx.default-release
            Profiles/*) profile="''${raw#Profiles/}" ;;
            # Default=1 из [ProfileN] — это индекс, не имя каталога
            *) profile="" ;;
          esac
        fi
        if [ -z "$profile" ] || [ ! -d "$ff_root/$profile" ]; then
          profile="$(find "$ff_root" -maxdepth 1 -type d -name '*.default*' -print -quit 2>/dev/null || true)"
          profile="''${profile##*/}"
        fi
        if [ -n "$profile" ] && [ -d "$ff_root/$profile" ]; then
          copy_chrome "$ff_root/$profile"
          found_profile=1
        fi
      done

      if [ "$found_profile" -eq 0 ]; then
        echo "Ark: профиль Firefox не найден — chrome применится после первого запуска Firefox." >&2
      fi

      # yt создаёт профиль в ~/.config/mozilla/firefox/yt-player
      copy_chrome "$HOME/.config/mozilla/firefox/yt-player"
      ) || echo "Ark: шаг userChrome не удался (не критично)" >&2
    '';
  };
}
