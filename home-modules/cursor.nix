{ config, ... }:
{
  home.pointerCursor = {
    enable = true;
    hyprcursor.enable = true;
    inherit (config.theme.cursor) package name size;
  };
}
