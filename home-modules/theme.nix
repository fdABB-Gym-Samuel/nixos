# Single source for the desktop's static theme: fonts, cursor, icons, shape.
# Colours are not set here: matugen generates them from the wallpaper at
# runtime (see ./theme/), with a Catppuccin Mocha fallback.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;

  fontType = types.submodule {
    options = {
      name = mkOption { type = types.str; };
      package = mkOption { type = types.package; };
    };
  };
  mkFont =
    name: package:
    mkOption {
      type = fontType;
      default = { inherit name package; };
    };
in
{
  imports = [ ./theme/engine.nix ];

  options.theme = {
    fonts = {
      sans = mkFont "Inter" pkgs.inter;
      serif = mkFont "Source Serif Pro" pkgs.source-serif-pro;
      mono = mkFont "Iosevka Nerd Font" pkgs.nerd-fonts.iosevka;
      emoji = mkFont "Noto Color Emoji" pkgs.noto-fonts-color-emoji;
      size = mkOption {
        type = types.int;
        default = 11;
      };
    };

    cursor = {
      package = mkOption {
        type = types.package;
        default = pkgs.bibata-cursors;
      };
      name = mkOption {
        type = types.str;
        default = "Bibata-Modern-Classic";
      };
      size = mkOption {
        type = types.int;
        default = 16;
      };
    };

    icons = {
      package = mkOption {
        type = types.package;
        default = pkgs.papirus-icon-theme;
      };
      name = mkOption {
        type = types.str;
        default = "Papirus-Dark";
      };
    };

    shape = {
      gapsIn = mkOption {
        type = types.int;
        default = 10;
      };
      gapsOut = mkOption {
        type = types.attrsOf types.int;
        default = {
          top = 6;
          right = 30;
          bottom = 30;
          left = 30;
        };
      };
      rounding = mkOption {
        type = types.int;
        default = 3;
      };
      borderSize = mkOption {
        type = types.int;
        default = 2;
      };
      opacity = {
        terminal = mkOption {
          type = types.float;
          default = 0.8;
        };
        bar = mkOption {
          type = types.float;
          default = 0.92;
        };
      };
    };

    matugen = {
      scheme = mkOption {
        type = types.str;
        default = "scheme-tonal-spot";
      };
      contrast = mkOption {
        type = types.float;
        default = 0.0;
      };
    };

    dir = mkOption {
      type = types.str;
      default = "${config.xdg.cacheHome}/theme";
      description = "Where matugen writes the generated colour files (outside the Nix store).";
    };

    wallpaperDir = mkOption {
      type = types.str;
      default = "${config.home.homeDirectory}/images/backgrounds";
      description = "The wallpapers the wallpaper script cycles through.";
    };
  };
}
