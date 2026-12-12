# ─────────────────────────────────────────────────────────────────────────────
#  Рабочий стол: Hyprland, порталы, dconf.
#
#  Hyprland берётся из nixpkgs 26.11 (0.57.2) — в нём уже есть Lua-конфиг,
#  поэтому ~/.config/hypr/hyprland.lua подхватывается как на Arch.
#  Home-manager-модуль wayland.windowManager.hyprland НЕ используется: он
#  сгенерировал бы hyprland.conf, который при наличии Lua игнорируется.
# ─────────────────────────────────────────────────────────────────────────────
{ config, lib, pkgs, ... }:
let
  # ScreenCast тоже отдаём luminous: hyprland-портал не отдаёт поток RustDesk,
  # работает (сессия создаётся, но поток не отдаётся), а luminous умеет и
  # ScreenCast, и RemoteDesktop, и при запущенном хелпере спрашивает монитор
  # через сокет. Порядок: luminous первым.
  screenCast = [ "luminous" ];

  # RemoteDesktop (эмуляция ввода для RustDesk) умеет только luminous —
  # xdg-desktop-portal-hyprland этот интерфейс не реализует.
  remoteDesktop = [ "luminous" ];

  portalConfig = {
    default = [
      "hyprland"
      "gtk"
    ];
    "org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
    "org.freedesktop.impl.portal.ScreenCast" = screenCast;
    "org.freedesktop.impl.portal.RemoteDesktop" = remoteDesktop;
  };
in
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

  # Портал: ScreenCast — Hyprland (+luminous), RemoteDesktop — luminous
  # (нужно RustDesk), выбор файлов — yazi через termfilechooser, остальное gtk.
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
      xdg-desktop-portal-termfilechooser
      xdg-desktop-portal-luminous
    ];
    config = {
      hyprland = portalConfig;
      # общий fallback (для не-Hyprland сессий); без default портал уходит
      # в лексикографический порядок реализаций
      common = portalConfig;
    };
  };
}
