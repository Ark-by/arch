# ─────────────────────────────────────────────────────────────────────────────
#  Ark-by · ветка nix · NixOS 26.11 «Zokor»
#
#  Это тот же репозиторий, что и ветка links (Arch), но системный слой теперь
#  декларативный: пакеты, SDDM с темой ark, NVIDIA, порталы, RustDesk, uinput и
#  пользовательское окружение собираются из этого флейка.
#
#  Файлы конфигов (config/, extras/, sddm/, Firefox/) остаются обычными файлами
#  репозитория — home-manager линкует их в ~/.config «живыми» симлинками, чтобы
#  set-theme и правки на месте продолжали работать как на Arch.
#
#  Сборка/переключение (репозиторий лежит, например, в ~/arch):
#    sudo nixos-rebuild switch --flake "path:$HOME/arch#nixos"
#  или просто:
#    sudo ./deploy.sh
#
#  Подробности — nix/README.md.
# ─────────────────────────────────────────────────────────────────────────────
{
  description = "Ark-by: NixOS 26.11 + Hyprland + Quickshell + SDDM ark";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nixpkgs, home-manager, ... }:
    let
      system = "x86_64-linux";
    in
    {
      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit self; };
        modules = [
          # значения этой машины (генерирует deploy.sh, можно править руками)
          ./nix/machine.nix
          # объявления опций ark.*
          ./nix/options.nix
          # /etc/nixos/hardware-configuration.nix (копирует deploy.sh)
          ./nix/hardware.nix
          # система: загрузчик, сеть, звук, NVIDIA, шрифты, пакеты
          ./nix/system.nix
          # рабочий стол: Hyprland, порталы, polkit
          ./nix/desktop.nix
          # SDDM + тема ark
          ./nix/sddm.nix
          # пользователь ark + home-manager
          ./nix/users.nix

          home-manager.nixosModules.home-manager
        ];
      };

      # Для ручной проверки: nix run .#node-official -- --version
      packages.${system}.node-official =
        nixpkgs.legacyPackages.${system}.callPackage ./nix/pkgs/node-official.nix { };
    };
}
