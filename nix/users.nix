# ─────────────────────────────────────────────────────────────────────────────
#  Пользователь + home-manager.
#
#  Пакеты пользователя ставятся в его профиль (useUserPackages), конфиги —
#  nix/home.nix. Пароль здесь не задаётся: существующий пароль ark остаётся
#  как есть (NixOS не трогает passwd, если в конфиге нет password-полей).
# ─────────────────────────────────────────────────────────────────────────────
{ config, lib, pkgs, ... }:
let
  cfg = config.ark;
in
{
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;

    # Если ~/.config/<что-то> уже есть — home-manager отложит его в *.hm-bak,
    # а не упадёт на checkLinkTargets. overwriteBackup — чтобы повторный
    # switch не спотыкался о уже существующий бэкап.
    backupFileExtension = "hm-bak";
    overwriteBackup = true;

    extraSpecialArgs = {
      inherit (cfg) username repoDir stateVersion;
    };

    users.${cfg.username} = import ./home.nix;
  };
}
