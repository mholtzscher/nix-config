{
  pkgs,
  inputs,
  options,
  ...
}:
{
  # NixOS Desktop Environment Configuration
  # This module provides a complete desktop environment setup including:
  # - Niri window manager + Noctalia integration
  # - Gaming tools and configuration
  # - Theming (GTK, Qt, dark mode)
  # - Web applications as native apps

  imports = [
    ./packages.nix # Desktop packages, fonts, 1Password
    ./composition.nix # Niri window manager + Noctalia integration
    ./gaming.nix # Gaming tools (Steam, MangoHud, etc.)
    ./webapps.nix # Web applications as native apps
  ];

  # MakeMKV uses the SCSI generic device to send MMC commands to the drive.
  # systemd's default udev rules restrict cdrom access to optical SCSI devices.
  boot.kernelModules = [ "sg" ];

  users.users.michael.extraGroups = [ "cdrom" ];

  # Keep the user manager and its services running at boot and after logout.
  users.users.michael.linger = true;
  programs.ssh.extraConfig = ''
    Include ${
      inputs.rex.packages.${pkgs.stdenv.hostPlatform.system}.rex
    }/share/rex/ssh_config.d/50-rex.conf
  '';

  # Run unpatched dynamically linked binaries built for conventional Linux systems.
  programs.nix-ld.enable = true;
  # Keep nix-ld's base set and add the Electron runtime terminal-browser (installed by Mise) links.
  programs.nix-ld.libraries =
    options.programs.nix-ld.libraries.default
    ++ (with pkgs; [
      alsa-lib
      at-spi2-atk
      at-spi2-core
      atk
      cairo
      cups
      dbus
      expat
      glib
      gtk3
      libgbm
      libx11
      libxcb
      libxcomposite
      libxdamage
      libxext
      libxfixes
      libxkbcommon
      libxrandr
      nspr
      nss
      pango
    ]);

  # services.ollama = {
  #   enable = true;
  #   # Keep this override until nixpkgs provides Ollama 0.35.1 or newer.
  #   package = pkgs.ollama-cuda.overrideAttrs (oldAttrs: {
  #     version = "0.35.1";
  #     src = pkgs.fetchFromGitHub {
  #       owner = "ollama";
  #       repo = "ollama";
  #       tag = "v0.35.1";
  #       hash = "sha256-5qJyJhqL/Zhfq2s/Z3x5Sq0GFgBai812cQkgNq82nm4=";
  #     };
  #     vendorHash = "sha256-45FfI47tNHBPYOBLRrwuhADCUtkjAhlFrExlEy9piMI=";
  #     passthru = oldAttrs.passthru // {
  #       llamaCppVersion = "b11232";
  #       llamaCppSrc = pkgs.fetchFromGitHub {
  #         owner = "ggml-org";
  #         repo = "llama.cpp";
  #         tag = "b11232";
  #         hash = "sha256-2+yobqi5pOI8FyMK2StFIWAOLR2JgQGh/7gX6o4k8JU=";
  #       };
  #     };
  #   });
  # };
}
