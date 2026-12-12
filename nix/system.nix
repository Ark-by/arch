# ─────────────────────────────────────────────────────────────────────────────
#  Системный слой NixOS.
#
#  Собран из Arch-установки (packages.txt + install-v2.sh), но декларативно:
#    • никакого pacman/yay — всё из nixpkgs;
#    • ufw не ставится: на NixOS файрвол штатный (networking.firewall);
#    • nvidia-open и pipewire настраиваются модулями NixOS, а не руками.
# ─────────────────────────────────────────────────────────────────────────────
{ config, lib, pkgs, ... }:
let
  cfg = config.ark;
  # Политики Firefox лежат в репозитории. Если файла нет (неполный клон),
  # не валим сборку — просто не задаём политики.
  firefoxPoliciesFile = ../Firefox/policies/policies.json;
  firefoxPolicies =
    if builtins.pathExists firefoxPoliciesFile then
      (builtins.fromJSON (builtins.readFile firefoxPoliciesFile)).policies
    else
      { };

  # GTK-настройки (~/.config/gtk-3.0/settings.ini) просят breeze_cursors, но
  # самой темы в системе не было — GTK уходил в fallback, а RustDesk ругался
  # "Unable to load from the cursor theme". Копируем только курсоры (16 МБ),
  # а не весь KDE-стек: в замыкание системы попадут лишь иконки.
  breezeCursors = pkgs.runCommand "breeze-cursors" { } ''
    mkdir -p $out/share/icons
    cp -rL ${pkgs.kdePackages.breeze}/share/icons/breeze_cursors $out/share/icons/
  '';
in
{
  # Официальный Node (nodejs.org) — нужен dsh: его нативный аддон не понимает
  # Node, собранный nixpkgs (см. nix/pkgs/node-official.nix).
  nixpkgs.overlays = [
    (final: prev: {
      node-official = final.callPackage ./pkgs/node-official.nix { };

      # xdg-desktop-portal-luminous 0.1.22 создаёт виртуальную клавиатуру
      # RemoteDesktop с жёстко зашитой раскладкой "us" и группой 0, поэтому
      # Alt+Shift из RustDesk не переключал на русский. Патч: us,ru +
      # переключение группы раскладки (nix/pkgs/luminous-keymap.patch).
      xdg-desktop-portal-luminous = prev.xdg-desktop-portal-luminous.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./pkgs/luminous-keymap.patch ];
      });
    })
  ];

  # ── Nix ────────────────────────────────────────────────────────────────────
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [
      "root"
      cfg.username
    ];
    auto-optimise-store = true;
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  nix.optimise.automatic = true;

  # rustdesk-flutter — свободный (AGPL), но NVIDIA-драйвер несвободный,
  # поэтому allowUnfree нужен всё равно.
  nixpkgs.config.allowUnfree = true;

  # ── загрузчик ─────────────────────────────────────────────────────────────
  # Инсталлятор NixOS уже создал загрузочные записи; здесь только повторяем
  # ту же схему, чтобы nixos-rebuild обновлял меню.
  boot.loader.systemd-boot.enable = lib.mkIf (cfg.bootLoader == "systemd-boot") true;
  boot.loader.systemd-boot.configurationLimit = lib.mkIf (cfg.bootLoader == "systemd-boot") 10;
  boot.loader.efi.canTouchEfiVariables = cfg.firmware == "efi";
  boot.loader.efi.efiSysMountPoint = cfg.efiMountPoint;

  # GRUB: EFI или BIOS — зависит от прошивки (ark.firmware).
  boot.loader.grub = lib.mkIf (cfg.bootLoader == "grub") {
    enable = true;
    efiSupport = cfg.firmware == "efi";
    device = if cfg.firmware == "efi" then "nodev" else cfg.grubDevice;
    configurationLimit = 10;
  };

  assertions = [
    {
      assertion = !(cfg.bootLoader == "grub" && cfg.firmware == "bios") || cfg.grubDevice != "";
      message = "Для GRUB на BIOS задайте ark.grubDevice (например /dev/nvme0n1) в nix/machine.nix.";
    }
  ];

  boot.kernelModules = [ "uinput" ];

  # RustDesk (удалённое управление) на Wayland: /dev/uinput для эмуляции ввода.
  services.udev.extraRules = ''
    KERNEL=="uinput", GROUP="input", MODE="0660", OPTIONS+="static_node=uinput"
  '';

  # ── сеть и время ──────────────────────────────────────────────────────────
  networking.hostName = cfg.hostName;
  networking.networkmanager.enable = true;
  networking.firewall.enable = true;
  # RustDesk Direct IP Access (direct-server=Y): входящий TCP 21118.
  # Нужно только для прямых LAN-подключений; наружу порт не пробрасывать.
  networking.firewall.allowedTCPPorts = [ 21118 ];
  time.timeZone = cfg.timeZone;
  i18n.defaultLocale = "en_US.UTF-8";

  # ── звук ──────────────────────────────────────────────────────────────────
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  services.pulseaudio.enable = false;

  # ── графика: NVIDIA RTX 3050 (Ampere → open-модули) ───────────────────────
  hardware.graphics.enable = true;
  # services.xserver.enable нужен, чтобы SDDM работал в X11-режиме (assert
  # display-manager). Сами nvidia-модули подключаются по videoDrivers.
  services.xserver.enable = true;
  services.xserver.videoDrivers = [ "nvidia" ];
  services.xserver.xkb = {
    layout = "us,ru";
    options = "grp:alt_shift_toggle";
  };
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
  };

  # ── шрифты ────────────────────────────────────────────────────────────────
  fonts.packages = with pkgs; [
    noto-fonts
    # в nixpkgs 26.x пакет переименован (noto-fonts-emoji — throw-алиас)
    noto-fonts-color-emoji
    nerd-fonts.jetbrains-mono
  ];

  # ── btrfs и подкачка в RAM ────────────────────────────────────────────────
  # autoScrub включает assert, что есть хотя бы один btrfs-раздел.
  services.btrfs.autoScrub.enable = lib.mkIf (
    lib.any (fs: fs.fsType == "btrfs") (lib.attrValues config.fileSystems)
  ) true;
  zramSwap.enable = true;

  # ── Firefox: тот же пакет и те же политики, что на Arch ───────────────────
  programs.firefox = {
    enable = true;
    policies = firefoxPolicies;
  };

  # ── пакеты ────────────────────────────────────────────────────────────────
  # Соответствие packages.txt/aur.txt → nixpkgs:
  #   base/base-devel/linux/linux-firmware/mkinitcpio/sudo  — в NixOS из коробки
  #   amd-ucode/mesa/qt6-wayland/zram-generator/xdg-utils   — модули NixOS
  #   nvidia-open/nvidia-utils                              — hardware.nvidia
  #   pipewire*/wireplumber/gst-plugin-pipewire/libpulse    — services.pipewire
  #   hyprland/xdg-desktop-portal-hyprland                  — nix/desktop.nix
  #   firefox                                               — programs.firefox
  #   yay/rustdesk-bin/ttt-bin/xdg-desktop-portal-termfilechooser(AUR)
  #     → yay не нужен; rustdesk-flutter — ниже; termfilechooser — в nixpkgs;
  #       ttt в nixpkgs нет (см. nix/README.md).
  environment.systemPackages = with pkgs; [
    # базовое
    git
    curl
    wget
    jq
    gh
    _7zz
    unzip
    file
    which
    nano
    micro
    btrfs-progs
    efibootmgr
    pciutils
    usbutils
    procps
    libnotify
    glib
    hicolor-icon-theme
    adwaita-icon-theme
    breezeCursors

    # рабочий стол и утилиты
    kitty
    yazi
    zed-editor
    quickshell
    dunst
    uwsm
    hyprpolkitagent
    fastfetch
    playerctl
    brightnessctl
    wl-clipboard
    cliphist
    grim
    slurp
    xdg-utils
    xdg-desktop-portal-gtk
    xdg-desktop-portal-termfilechooser

    # Node.js нужен для `dsh web` (кнопка DeepSeek в баре) — сам dsh ставится
    # отдельно через npm, см. nix/README.md.
    nodejs
    imagemagick
    less
  ]
  ++ lib.optional cfg.enableRustdesk pkgs.rustdesk-flutter;

  # RustDesk-сервис для доступа без входа в систему. Пакет rustdesk-flutter
  # своего systemd-юнита не поставляет — объявляем сами (по умолчанию выкл.).
  systemd.services.rustdesk = lib.mkIf (cfg.enableRustdesk && cfg.enableRustdeskService) {
    description = "RustDesk remote desktop service";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.rustdesk-flutter}/bin/rustdesk --service";
      Restart = "always";
      RestartSec = 3;
    };
  };

  # ── пользователь ──────────────────────────────────────────────────────────
  users.users.${cfg.username} = {
    isNormalUser = true;
    description = "Ark";
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "render"
      "input"
    ];
    shell = pkgs.fish;
  };

  programs.fish.enable = true;

  # ── stateVersion ──────────────────────────────────────────────────────────
  # Значение из nix/machine.nix. После установки не меняется.
  system.stateVersion = cfg.stateVersion;
}
