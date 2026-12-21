# NixOS Configuration

NixOS configuration for `nixos-desktop`. Both Macs (personal and work) and
Wanda are managed by [mholtzscher/workstation](https://github.com/mholtzscher/workstation)
with Mise. They do not use Nix, nix-darwin, or standalone Home Manager.

## Managed Hosts

| Host | Configuration | Role |
| --- | --- | --- |
| `nixos-desktop` | `nixosConfigurations.nixos-desktop` | Niri/Noctalia desktop, development, gaming, and NVIDIA support |

## Ownership

- **NixOS** manages the desktop's OS, services, compositor, gaming integration, and hardware settings.
- **Home Manager** manages NixOS user integration and remaining Nix packages.
- **Mise/workstation** manages development runtimes, most CLIs, editor configuration,
  shell startup files, agent tools, and other writable dotfiles across machines.
- **Macs and Wanda** use Mise outside Nix. There are no Mac hosts, Darwin builders,
  `nix-darwin` inputs, or standalone Home Manager outputs in this flake.

Mise installs `brew:` and `brew-cask:` packages directly, without requiring the
Homebrew CLI. The `/opt/homebrew` prefix still holds packages and must not be deleted.

## Prerequisites

- NixOS with `nix-command` and `flakes` enabled.
- Git for the repository.
- Home Manager is provided by the flake input.

## Structure

```text
flake.nix                         # Inputs and NixOS host declarations
lib/default.nix                   # mkSystem (NixOS) builder
hosts/
  nixos/nixos-desktop/             # System entrypoint, hardware, users
modules/
  shared/                         # Nix settings and shared system modules
  nixos/                          # Core NixOS configuration
    hosts/nixos-desktop/           # Desktop composition, gaming, packages
  home-manager/
    home.nix                      # Shared NixOS user configuration
    packages.nix                  # Remaining Nix-managed user packages
    programs/                     # Reusable NixOS user modules
    hosts/                        # Desktop user settings
    files/                        # NixOS-managed assets
pkgs/                             # Custom packages
scripts/                          # Validation, updates, and utilities
docs/                             # Layout, editing, and validation references
```

## Validate

Follow [docs/NIX_WORKFLOW.md](docs/NIX_WORKFLOW.md):

```sh
./scripts/agent-validate.sh
```

The script formats all Nix files and builds the local NixOS system. On macOS
and non-NixOS Linux hosts it exits before formatting or calling Nix. Validate
this repository on NixOS instead.

## Apply — User Only

After validation, the user may apply on `nixos-desktop`:

```sh
nh os switch
```

The Mise-managed `nb` and `nup` helpers wrap NixOS builds and updates on
NixOS. Nix maintenance commands and status hooks are not loaded on Macs.

Agents never apply Nix changes. `nix flake update` runs only when explicitly requested.

## Mac Workstations

Mac configuration lives in the writable Mise files, not this checkout:

```sh
mise dot sync
mise dot pull
mise run macos:security -- --check
```

The shared configuration and personal/work profiles select apps and tools.
`macos:security` maintains native Touch ID sudo with session reattachment and
disabled guest login. Its `--check` mode verifies without applying policy changes.

## Editing and Adding Hosts

- [docs/common-tasks.md](docs/common-tasks.md): packages, programs, managed files, and custom package updaters.
- [docs/add-host.md](docs/add-host.md): NixOS host setup.
- [docs/layout.md](docs/layout.md): module flow and builder arguments.
- [docs/platform-guidelines.md](docs/platform-guidelines.md): host boundaries and compatibility platform flags.
- [docs/CODING_STANDARDS.md](docs/CODING_STANDARDS.md): implementation conventions.
- [docs/SECRETS_WORKFLOW.md](docs/SECRETS_WORKFLOW.md): secret management through `./scripts/secrets`; never inline plaintext secrets.
- [AGENTS.md](AGENTS.md): repository safety and required reading.

Existing modules retain `isDarwin = false` and `isLinux = true` for compatibility.
Use host modules and capability flags for new Linux-specific behavior.

## Flake Inputs

- `nixpkgs`: Linux packages.
- `home-manager`: NixOS user environments.
- `catppuccin`: system and user theming.
- `melt`: the Linux CLI package.
- `noctalia`, `noctalia-greeter`: desktop shell and greeter.
- `rex`: terminal multiplexer CLI and user server.
- `hex`: voice dictation for `nixos-desktop`.

Migration specs and [the restoration reference](docs/nix-restoration.md) are
retained for history. Their retired Mac and Wanda paths are not current
configuration.

## License and Contributing

Personal configuration; use it as reference or inspiration for your own setup.
