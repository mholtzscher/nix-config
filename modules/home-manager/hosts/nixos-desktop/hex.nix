{ inputs, ... }:

{
  imports = [ inputs.hex.homeManagerModules.default ];

  # niri's GlobalShortcuts portal refuses Hex's shortcut, so niri.kdl binds
  # Ctrl+Shift+Alt+Y to `hex dictation toggle`. Hex pastes with wl-copy and wtype.
  programs.hex = {
    enable = true;
    autostart = true;
    shortcut = "control+shift+option+y";
    model = "parakeet_v3";
    installModel = true;
    settings = {
      shortcut_mode = "hold";
      # Ctrl+Shift+V, so dictation pastes into Ghostty; browsers and Vesktop
      # accept it as paste-as-plain-text.
      paste_with_shift = true;
    };
  };

  # programs.mangohud.enableSessionWide exports MANGOHUD=1 to every Vulkan app,
  # which drew the FPS overlay on Hex's dictation popup.
  systemd.user.services.hex.Service.Environment = [ "DISABLE_MANGOHUD=1" ];
}
