{ pkgs, ... }:
{
  boot = {
    kernelPackages = pkgs.linuxPackages;

    # Bootloader configuration
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };

    # Wipe /tmp on every boot so abandoned build dirs (e.g. go-build*) don't pile up.
    tmp.cleanOnBoot = true;

    # Increase vm.max_map_count for games that need it (some Proton games)
    kernel.sysctl = {
      "vm.max_map_count" = 2147483642;
    };
  };
}
