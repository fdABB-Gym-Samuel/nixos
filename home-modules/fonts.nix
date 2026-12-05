{ config, ... }:
let
  f = config.theme.fonts;
in
{
  fonts = {
    fontconfig = {
      enable = true;
      antialiasing = true;
      subpixelRendering = "none";
      defaultFonts = {
        serif = [
          f.serif.name
          "Liberation Serif"
        ];
        sansSerif = [ f.sans.name ];
        monospace = [ f.mono.name ];
        emoji = [ f.emoji.name ];
      };
    };
  };
}
