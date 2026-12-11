# ─────────────────────────────────────────────────────────────────────────────
#  Рабочий стол: Hyprland, порталы, dconf.
#
#  Hyprland берётся из nixpkgs 26.05 (0.55.4) — в нём уже есть Lua-конфиг,
#  поэтому ~/.config/hypr/hyprland.lua подхватывается как на Arch.
#  Home-manager-модуль wayland.windowManager.hyprland НЕ используется: он
#  сгенерировал бы hyprland.conf, который при наличии Lua игнорируется.
# ─────────────────────────────────────────────────────────────────────────────
{ config, lib, pkgs, ... }:
{
  programs.hyprland = {
    enable = true;
    xwayland.enable = true;

    # uwsm-сессия: если понадобится systemd-интеграция, включите
    # withUWSM = true здесь (тогда смените defaultSession на hyprland-uwsm).
  };

  # Пакет uwsm (запуск Hyprland с TTY вручную), но без programs.uwsm.enable:
  # он переключил бы dbus на broker, хотя сессия стартует обычным hyprland.desktop.
  environment.systemPackages = [ pkgs.uwsm ];

  # GTK-темы/настройки приложений (часть программ читает dconf).
  programs.dconf.enable = true;

  # Портал: ScreenCast отдаём Hyprland (нужен RustDesk/Firefox), выбор файлов —
  # yazi через termfilechooser, остальное — gtk.
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
      xdg-desktop-portal-termfilechooser
    ];
    config = {
      hyprland = {
        default = [
          "hyprland"
          "gtk"
        ];
        "org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
      };
      # общий fallback (для не-Hyprland сессий); без default портал уходит
      # в лексикографический порядок реализаций
      common = {
        default = [
          "hyprland"
          "gtk"
        ];
        "org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
      };
    };
  };
}
