# Repo Layout

Reference for repo structure and module flow.

## Current Hosts

- NixOS: `nixos-desktop`
- Macs and Wanda are managed by `mholtzscher/workstation` through Mise, not this flake.

## Top-Level Layout

- `flake.nix`: flake inputs and host declarations
- `lib/default.nix`: shared NixOS builder (`mkSystem`)
- `hosts/`: host entrypoints and host-owned source files
- `modules/nixos/`: NixOS system modules
- `modules/shared/`: shared system-level modules
- `modules/home-manager/`: NixOS user config; Macs and Wanda use Mise
- `pkgs/`: custom packages

## Hosts

```text
hosts/
  nixos/
    nixos-desktop/
```

- `hosts/nixos/<host>/default.nix`: NixOS host entrypoint
- `hosts/nixos/<host>/hardware-configuration.nix`: generated hardware config

## Modules

```text
modules/
  nixos/
    nixos.nix
    hosts/nixos-desktop/
  shared/
    nix-settings.nix
  home-manager/
    home.nix
    packages.nix
    programs/
    hosts/
    files/
```

- `modules/nixos/nixos.nix`: core NixOS services and system config
- `modules/nixos/hosts/<host>/`: host-specific NixOS modules
- `modules/home-manager/home.nix`: shared home-manager entrypoint
- `modules/home-manager/programs/`: reusable NixOS user program modules
- `modules/home-manager/hosts/<host>/`: host-specific user config
- `modules/home-manager/files/`: managed dotfiles and assets

## Builder Model

- `mkSystem`: builds NixOS systems
- Common module args: `currentSystemName`, `currentSystemUser`, `isDarwin`, `isLinux`, `inputs`, `isWork`
- Legacy platform args remain compatible: `isDarwin = false`, `isLinux = true` for all Nix hosts.
- NixOS-only args: `currentSystem`, `graphical`, `gaming`

## Module Flow

- NixOS: host -> `modules/shared` -> home-manager -> `modules/nixos` -> optional graphical modules

## Notes

- Mise manages Mac tools, apps, fonts, preferences, security policy, and dotfiles. Neither Nix nor Homebrew is required on the Macs.
- Put shared user programs in `modules/home-manager/programs/`
- Put machine-specific behavior under `modules/*/hosts/<host>/`
- Prefer platform guards for OS differences, host modules for machine differences
