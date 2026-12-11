# Опции этой машины. Значения пишет deploy.sh в nix/machine.nix,
# но их спокойно можно править руками — flake читает machine.nix.
{ lib, ... }:
{
  options.ark = {
    username = lib.mkOption {
      type = lib.types.str;
      default = "ark";
      description = "Основной пользователь NixOS (он же владелец ~/.config).";
    };

    repoDir = lib.mkOption {
      type = lib.types.str;
      default = "/home/ark/arch";
      description = ''
        Абсолютный путь к этому репозиторию. Из него home-manager делает
        «живые» симлинки в ~/.config (mkOutOfStoreSymlink), поэтому путь должен
        существовать в рантайме и совпадать с реальным клоном.
      '';
    };

    hostName = lib.mkOption {
      type = lib.types.str;
      default = "nixos";
      description = "Имя хоста.";
    };

    timeZone = lib.mkOption {
      type = lib.types.str;
      default = "Europe/Samara";
      description = "Часовой пояс (time.timeZone).";
    };

    stateVersion = lib.mkOption {
      type = lib.types.str;
      default = "26.05";
      description = ''
        system.stateVersion и home.stateVersion. Менять после первой установки
        нельзя — только при переустановке системы.
      '';
    };

    bootLoader = lib.mkOption {
      type = lib.types.enum [
        "systemd-boot"
        "grub"
      ];
      default = "systemd-boot";
      description = ''
        Чем грузится система. deploy.sh определяет по старому
        /etc/nixos/configuration.nix; если не угадал — поправьте здесь.
        Для GRUB ставится EFI-вариант (device = "nodev").
      '';
    };

    efiMountPoint = lib.mkOption {
      type = lib.types.str;
      default = "/boot";
      description = ''
        Куда смонтирован EFI-раздел (boot.loader.efi.efiSysMountPoint).
        Стандартно /boot; deploy.sh подхватывает значение из старого конфига.
      '';
    };

    firmware = lib.mkOption {
      type = lib.types.enum [
        "efi"
        "bios"
      ];
      default = "efi";
      description = ''
        Прошивка. Влияет на GRUB: для EFI ставится efiSupport + device="nodev",
        для BIOS — classic grub-install на ark.grubDevice.
        deploy.sh определяет по наличию /sys/firmware/efi.
      '';
    };

    grubDevice = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = ''
        Диск для GRUB в BIOS-режиме (например /dev/nvme0n1). Для EFI не нужен.
      '';
    };

    enableRustdesk = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Ставить RustDesk (rustdesk-flutter). Пакет свободный (AGPL), но его нет
        в бинарном кэше — собирается из исходников (Flutter + Rust), поэтому
        первый rebuild заметно длиннее.
      '';
    };

    enableRustdeskService = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Включить rustdesk.service — доступ к машине без входа в систему.
        Пакет rustdesk-flutter своего юнита не содержит, поэтому юнит
        объявляется в nix/system.nix.
      '';
    };
  };
}
