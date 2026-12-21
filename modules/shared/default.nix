{ ... }:
{
  # Shared NixOS system modules.
  imports = [
    ./nix-settings.nix
    ./tailscale.nix
  ];
}
