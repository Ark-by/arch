# ─────────────────────────────────────────────────────────────────────────────
#  Сгенерировано deploy.sh 2026-12-12 15:02. Правки не потеряются:
#  перезапись — только с --force.
# ─────────────────────────────────────────────────────────────────────────────
{ ... }:
{
  ark = {
    username = "ark";
    repoDir = "/home/ark/dotfiles";

    hostName = "nixos";
    timeZone = "Europe/Samara";

    # Версия, с которой система ВПЕРВЫЕ установлена (26.05 при обновлении
    # с 26.05; 26.11 для новой установки). Менять после установки нельзя.
    stateVersion = "26.05";

    bootLoader = "systemd-boot";
    efiMountPoint = "/boot";
    firmware = "efi";
    grubDevice = "";

    # RustDesk: сборка локальная, выключить --no-rustdesk.
    enableRustdesk = true;
    # Доступ без входа в систему (rustdesk.service): --rustdesk-service.
    enableRustdeskService = false;
  };
}
