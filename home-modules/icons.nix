{ config, pkgs, ... }:
let
  icons = config.theme.icons;
in
{
  theme.build.extraChecks = ''
    grep -qF '@define-color window_bg_color #1e1e2e;' $out/theme/gtk.css || fail "gtk window_bg_color"
    n=$(awk -F= '$1 == "active_colors" { print $2 }' $out/theme/qt6ct-colors.conf | tr , '\n' | grep -c '#ff\|#80')
    [ "$n" = 21 ] || fail "qt6ct: $n active colours, expected 21"
  '';

  home.packages = [ icons.package ];

  # Qt: Fusion with the wallpaper palette (qt6ct colour scheme).
  qt = {
    enable = true;
    platformTheme.name = "qt6ct";
    style.name = "Fusion";
    qt6ctSettings = {
      Appearance = {
        style = "Fusion";
        custom_palette = true;
        color_scheme_path = "${config.theme.dir}/qt6ct-colors.conf";
        icon_theme = icons.name;
        standard_dialogs = "xdgdesktopportal";
      };
    };
  };

  theme.templates.qt6ct = {
    input = ./theme/templates/qt6ct-colors.conf;
    output = "${config.theme.dir}/qt6ct-colors.conf";
  };

  # GTK: adw-gtk3 (GTK 3) and libadwaita (GTK 4) take their named colours
  # from the wallpaper palette via gtk.css.
  gtk = {
    enable = true;
    theme = {
      name = "adw-gtk3-dark";
      package = pkgs.adw-gtk3;
    };
    iconTheme = {
      inherit (icons) name package;
    };
  };

  xdg.configFile."gtk-3.0/gtk.css".source =
    config.lib.file.mkOutOfStoreSymlink "${config.theme.dir}/gtk.css";
  xdg.configFile."gtk-4.0/gtk.css".source =
    config.lib.file.mkOutOfStoreSymlink "${config.theme.dir}/gtk.css";
  theme.templates.gtk = {
    input = ./theme/templates/gtk.css;
    output = "${config.theme.dir}/gtk.css";
  };

  dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";
}
