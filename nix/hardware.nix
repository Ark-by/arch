# Подключение аппаратного конфига, который сгенерировал NixOS.
#
# deploy.sh копирует /etc/nixos/hardware-configuration.nix в nix/ рядом с этим
# файлом. Копия нужна потому, что flake собирается из своей директории: файл
# вне её Nix не увидит (если собирать через `path:` — увидит, но лучше держать
# всё в репозитории).
{ lib, ... }:
{
  imports = [
    (
      if builtins.pathExists ./hardware-configuration.nix then
        ./hardware-configuration.nix
      else
        throw ''
          Нет nix/hardware-configuration.nix — не могу собрать систему.

          Запустите из корня репозитория:
            sudo ./deploy.sh

          Скрипт скопирует файл из /etc/nixos и запишет nix/machine.nix.
          Если хотите вручную:
            cp /etc/nixos/hardware-configuration.nix nix/
        ''
    )
  ];
}
