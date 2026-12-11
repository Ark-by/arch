# ─────────────────────────────────────────────────────────────────────────────
#  Экран входа: SDDM + тема «ark» (QML из sddm/ark).
#
#  На Arch это делал sddm/install-sddm.sh: копировал тему в
#  /usr/share/sddm/themes/ark, писал /etc/sddm.conf.d/ark.conf и включал sddm.
#  Здесь то же самое, но пакетом: тема собирается в store, а модуль SDDM сам
#  кладёт её в /run/current-system/sw/share/sddm/themes (ThemeDir).
# ─────────────────────────────────────────────────────────────────────────────
{ config, lib, pkgs, ... }:
let
  # Обои по умолчанию — тот же файл, что и в sddm/install-sddm.sh.
  defaultWallpaper = ../extras/Wallpapers/wallhaven-x6yg5l.png;

  # Если клон неполный (нет sddm/ark или обоев), не валим сборку: тема
  # просто не ставится, остаётся штатная тема SDDM.
  hasTheme = builtins.pathExists ../sddm/ark;
  hasWallpaper = builtins.pathExists defaultWallpaper;

  arkTheme = pkgs.stdenvNoCC.mkDerivation {
    pname = "sddm-theme-ark";
    version = "1.0";

    src = ../sddm/ark;

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/share/sddm/themes/ark
      cp -r $src/. $out/share/sddm/themes/ark/
      ${lib.optionalString hasWallpaper "cp ${defaultWallpaper} $out/share/sddm/themes/ark/background.png"}

      # Main.qml линкует background.png относительно темы — путь уже на месте.
      chmod -R u+w,go+rX $out/share/sddm/themes/ark

      runHook postInstall
    '';

    meta = {
      description = "SDDM-тема Ark (Dracula / Tokyo Night) из Ark-by/arch";
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
    };
  };
in
{
  services.displayManager.sddm = {
    enable = true;

    # Должно совпадать с именем каталога в $out/share/sddm/themes/.
    theme = lib.mkIf hasTheme "ark";

    # Гретер Qt6; Wayland-режим не включаем — на Arch использовался X11
    # (services.xserver.enable и так true ради SDDM).
    settings = {
      General = {
        Numlock = "on";
      };
    };
  };

  # Пакет в systemPackages нужен, чтобы каталог темы появился в ThemeDir
  # (environment.pathsToLink = [ "/share/sddm" ] делает модуль SDDM).
  environment.systemPackages = lib.optional hasTheme arkTheme;

  # Сессия по умолчанию — Hyprland. Сам .desktop-файл сессии ставит
  # programs.hyprland, поэтому sessionPackages здесь не дублируем.
  services.displayManager.defaultSession = "hyprland";

  # Если темы нет — предупреждаем на сборке, иначе SDDM покажет пустой экран.
  warnings = lib.optional (!hasTheme) ''
    ark: не найден sddm/ark — тема экрана входа не установлена, SDDM будет пустым.
    Обновите репозиторий (git pull) и пересоберите систему.
  '';
}
