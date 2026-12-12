# Заглушка вместо старого /etc/nixos/configuration.nix.
#
# Система Ark собирается из /home/ark/dotfiles:
#   sudo nixos-rebuild switch --flake "path:/home/ark/dotfiles#nixos"
# или
#   sudo /home/ark/dotfiles/deploy.sh
#
# Если этот файл скопирован в /etc/nixos/configuration.nix, обычный
# `sudo nixos-rebuild switch` без --flake упадёт с этим сообщением,
# а не переключит систему на старый KDE-конфиг.
{ ... }:
{
  assertions = [
    {
      assertion = false;
      message = ''
        Система Ark собирается из /home/ark/dotfiles.
        Запустите:
          sudo nixos-rebuild switch --flake "path:/home/ark/dotfiles#nixos"
        или:
          sudo /home/ark/dotfiles/deploy.sh
      '';
    }
  ];
}
