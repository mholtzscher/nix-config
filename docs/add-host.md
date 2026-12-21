# Add Host

Reference for adding NixOS hosts.

Macs and non-NixOS hosts such as Wanda are managed through Mise in
`mholtzscher/workstation`. Do not add Darwin or standalone Home Manager targets
here.

## NixOS Host

1. Create `hosts/nixos/<hostname>/default.nix`
2. Create `modules/home-manager/hosts/<hostname>/default.nix`
3. Create `modules/nixos/hosts/<hostname>/` if the machine needs system-specific modules
4. Add host to `flake.nix`

```nix
nixosConfigurations.hostname = lib.mkSystem {
  name = "friendly-name";
  system = "x86_64-linux";
  hostPath = ./hosts/nixos/hostname;
  user = "username";
  graphical = true;
  gaming = false;
};
```

5. Generate hardware config:

```bash
nixos-generate-config --root /mnt --show-hardware-config > hosts/nixos/hostname/hardware-configuration.nix
```

- `graphical = true` enables graphical host modules and UI-related inputs
- `graphical = false` keeps the host headless
- `gaming = true` exposes the flag to modules; modules opt in explicitly
- Validate per `docs/NIX_WORKFLOW.md`

## Placement Rules

- Shared NixOS user config: `modules/home-manager/programs/`
- Host-specific user config: `modules/home-manager/hosts/<hostname>/`
- Host-specific NixOS system config: `modules/nixos/hosts/<hostname>/`
- Mac apps/fonts: Mise `[bootstrap.packages]`, outside this Nix repository
