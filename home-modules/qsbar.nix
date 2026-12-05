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

  programs.catppuccinBar =
    let
      system = pkgs.stdenv.hostPlatform.system;
      # The bar's own default layout, extended below rather than retyped.
      d = inputs.quickshell-bar.lib.defaults.dashboard;
      # A full-width Anki tile in extra rows under the default dashboard,
      # with the height grown so every grid cell keeps its current size.
      ankiRows = 4;
      rows = d.rows + ankiRows;
      cellHeight = (d.height - (d.rows - 1) * d.gap) / d.rows;
    in
    {
      enable = true;
      installFonts = true; # JetBrainsMono Nerd Font
      # Launched from Hyprland via exec-once instead of a systemd service.
      systemd.enable = false;

      plugins = [
        {
          package = inputs.anki-bar.packages.${system}.default;
          settings = {
            decks = [
              {
                name = "HSK 3.0 (2026) – HSK 1 Vocabulary · HSKStory";
                url = "https://audio.hskstory.com/downloads/anki/hskstory-hsk1-anki-v11.apkg";
              }
            ];
            newPerDay = 20;
          };
        }
      ];

      bar.right = inputs.quickshell-bar.lib.defaults.bar.right ++ [ "anki" ];

      dashboard = {
        inherit rows;
        height = rows * cellHeight + (rows - 1) * d.gap;
        tiles = d.tiles ++ [
          {
            id = "anki";
            col = 0;
            row = d.rows;
            w = d.columns;
            h = ankiRows;
          }
        ];
      };
    };

  # `anki-bar login` (once, for AnkiWeb sync), and a font with Chinese
  # characters for the cards.
  home.packages = [
    inputs.anki-bar.packages.${pkgs.stdenv.hostPlatform.system}.helper
    pkgs.noto-fonts-cjk-sans
  ];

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
