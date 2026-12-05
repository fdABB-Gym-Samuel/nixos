{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  theme.build.extraChecks = ''
    q=$out/theme/qsbar.json
    [ "$(jq '.colors | keys | length' $q)" = 24 ] || fail "qsbar: expected 24 colours"
    [ "$(jq -r .colors.mauve $q)" = "#cba6f7" ] || fail "qsbar: mauve"
    [ "$(jq .theme.barRadius $q)" = 3 ] || fail "qsbar: barRadius"
  '';

  imports = [ inputs.quickshell-bar.homeManagerModules.default ];

  programs.catppuccinBar = {
    enable = true;
    installFonts = true; # JetBrainsMono Nerd Font
    # Launched from Hyprland via exec-once instead of a systemd service.
    systemd.enable = false;
  };

  # The bar reads this file and live-reloads it (qsbar change, out of this
  # repo). Colour names are Theme.qml's; static values are baked in from Nix.
  theme.templates.qsbar =
    let
      role = r: "{{colors.${r}.default.hex}}";
      colors =
        lib.mapAttrs (_: role) {
          crust = "surface_container_lowest";
          mantle = "surface_container_low";
          base = "surface";
          surface0 = "surface_container";
          surface1 = "surface_container_high";
          surface2 = "surface_container_highest";
          overlay0 = "outline";
          text = "on_surface";
          subtext1 = "on_surface_variant";
          subtext0 = "outline";
          mauve = "primary";
          lavender = "secondary";
        }
        // lib.genAttrs [
          "rosewater"
          "flamingo"
          "pink"
          "red"
          "maroon"
          "peach"
          "yellow"
          "green"
          "teal"
          "sky"
          "sapphire"
          "blue"
        ] role;
      shape = config.theme.shape;
    in
    {
      input = pkgs.writeText "qsbar.json" (
        builtins.toJSON {
          inherit colors;
          theme = {
            font = config.theme.fonts.mono.name;
            barMargin = shape.gapsOut.top;
            barMarginH = shape.gapsOut.left;
            barRadius = shape.rounding;
            barOpacity = shape.opacity.bar;
          };
        }
      );
      output = "${config.theme.dir}/qsbar.json";
    };
}
