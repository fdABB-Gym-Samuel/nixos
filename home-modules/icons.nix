{ config, pkgs, ... }:
let
  icons = config.theme.icons;
in
{
  home.packages = [ icons.package ];

  qt = {
    enable = true;
    platformTheme.name = "qt6ct";
    style = {
      name = "qt6ct";
      package = pkgs.papirus-icon-theme;
    };
    qt6ctSettings = {
      Appearance = {
        style = "kvantum";
        icon_theme = icons.name;
        standar_dialogs = "xdgdesktopportal";
      };
    };
  };

  gtk = {
    enable = true;
    iconTheme = {
      inherit (icons) name package;
    };
  };

}
