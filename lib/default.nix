{ inputs, self, ... }:
{
  # Builder for NixOS configurations.
  # NixOS Usage:
  #   mkSystem { name = "nixos-desktop"; system = "x86_64-linux"; hostPath = ./hosts/nixos/nixos-desktop; user = "michael"; graphical = true; gaming = true; }
  mkSystem =
    {
      name,
      system,
      hostPath,
      user ? "michael",
      graphical ? true,
      gaming ? false,
      isWork ? false,
    }:
    let
      # Keep the shared module argument contract; all Nix hosts are now NixOS.
      isDarwin = false;
      isLinux = true;
    in
    inputs.nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = {
        inherit
          inputs
          self
          user
          isWork
          ;
      };
      modules = [
        hostPath
        ../modules/shared

        # Global module arguments - available to all modules
        {
          _module.args = {
            currentSystem = system;
            currentSystemName = name;
            currentSystemUser = user;
            inherit
              isDarwin
              isLinux
              inputs
              isWork
              ;
            inherit graphical gaming;
          };
        }

        inputs.home-manager.nixosModules.home-manager
        {
          home-manager.sharedModules = [
            {
              _module.args = {
                inherit isWork;
                inherit isDarwin isLinux;
                currentSystemName = name;
                currentSystemUser = user;
              };
            }
          ];
        }
        ../modules/nixos
        inputs.catppuccin.nixosModules.catppuccin
      ]
      ++ (if graphical then [ ../modules/nixos/hosts/nixos-desktop ] else [ ]);
    };
}
