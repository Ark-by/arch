# ─────────────────────────────────────────────────────────────────────────────
#  Значения этой машины.
#
#  Файл создаёт deploy.sh (при первом запуске) и перезаписывает только с --force.
#  Если правите руками — просто меняйте значения, структура не важна.
# ─────────────────────────────────────────────────────────────────────────────
{ ... }:
{
  ark = {
    username = "ark";
    repoDir = "/home/ark/arch";

    hostName = "nixos";
    timeZone = "Europe/Samara";

    # Менять после установки НЕЛЬЗЯ (это «первая версия» системы).
    stateVersion = "26.05";

    # deploy.sh подставит grub, если нашёл его в старом configuration.nix.
    bootLoader = "systemd-boot";

    # Куда смонтирован EFI-раздел (обычно /boot, иногда /efi).
    efiMountPoint = "/boot";

    # Прошивка (efi/bios) и диск для GRUB в BIOS-режиме.
    firmware = "efi";
    grubDevice = "";

    # RustDesk: свободный, но собирается из исходников. Можно выключить.
    enableRustdesk = true;

    # Доступ без входа в систему (rustdesk.service).
    enableRustdeskService = false;
  };
}
