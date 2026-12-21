{ isDarwin, ... }:
{
  # Mise owns the writable config, theme, shader, and native macOS app.
  # Keep the Linux package for NixOS desktop integration.
  programs.ghostty.enable = !isDarwin;
  catppuccin.ghostty.enable = false;
}
