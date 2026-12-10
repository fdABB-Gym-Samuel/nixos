{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  theme.build.extraChecks = ''
    # The bar's whole config: the Nix layout and plugins, colours from the palette.
    q=$out/theme/qsbar.json
    [ "$(jq '.theme.colors | keys | length' $q)" = 24 ] || fail "qsbar: expected 24 theme colours"
    [ "$(jq -r .theme.colors.mauve $q)" = "#cba6f7" ] || fail "qsbar: theme mauve"
    [ "$(jq -c .bar.left $q)" = '["anki"]' ] || fail "qsbar: bar layout missing"
    [ "$(jq .dashboard.columns $q)" = 24 ] || fail "qsbar: dashboard layout missing"
    [ "$(jq -r '.plugins[0].id' $q)" = anki ] || fail "qsbar: anki plugin missing"
    [ "$(jq -r '.plugins[0].settings.pillIcon' $q)" = 中文 ] || fail "qsbar: anki pill icon"
    idle=$(jq -r '.plugins[0].settings.idleQml' $q)
    grep -q 'images/memes/study_break' "$idle" && ! grep -q '@memes@' "$idle" || fail "qsbar: idle view image folder"
    # The bar watches this file: it must be replaced whole (renamed into place),
    # never seen half-written, or the bar briefly falls back to its defaults.
    inode=$(stat -c %i $q)
    matugen json ${config.theme.build.fallbackJson} -m dark -c cfg.toml -q
    [ "$(stat -c %i $q)" != "$inode" ] || fail "qsbar: config rewritten in place, not replaced"
    jq -e .theme.colors.base $q >/dev/null || fail "qsbar: replaced config is not complete"
  '';

  imports = [ inputs.quickshell-bar.homeManagerModules.default ];

  programs.catppuccinBar =
    let
      system = pkgs.stdenv.hostPlatform.system;
      # The bar's own default layout, extended below rather than retyped.
      d = inputs.quickshell-bar.lib.defaults.dashboard;
      # A big Anki box to the left of the default dashboard, as large as the
      # default tiles together: the grid doubles in width (each cell keeps its
      # size) and the default tiles move right.
      ankiColumns = d.columns;
      awake = config.systemd.user.services ? awake-mode;
    in
    {
      enable = true;
      installFonts = true; # JetBrainsMono Nerd Font
      # Launched from Hyprland via exec-once instead of a systemd service.
      systemd.enable = false;

      plugins =
        lib.optional awake {
          package = inputs.quickshell-bar.lib.mkPlugin pkgs {
            pname = "awake-mode-bar";
            id = "awake";
            qmlModule = "AwakeBar";
            barItems.default = "AwakePill.qml";
            src = pkgs.writeTextDir "AwakePill.qml" ''
              import Quickshell.Io
              import QtQuick
              import CatppuccinBar

              Pill {
                id: pill
                property var settings: ({})
                property string pluginId: ""
                property bool awake: false

                icon: awake ? "󰅶" : "󰛊"
                iconSize: 24
                accent: awake ? Theme.peach : Theme.overlay0
                active: awake
                onClicked: toggle.running = true

                Process {
                  id: check
                  command: [ "systemctl", "--user", "is-active", "--quiet", "awake-mode.service" ]
                  onExited: (code) => pill.awake = code === 0
                }
                Process {
                  id: toggle
                  command: [ "awake-mode" ]
                  onExited: check.running = true
                }
                Timer {
                  interval: 3000
                  running: true
                  repeat: true
                  triggeredOnStart: true
                  onTriggered: check.running = true
                }
              }
            '';
          };
        }
        ++ [
          {
            package = inputs.anki-bar.packages.${system}.default;
            settings = {
              decks = [
                {
                  name = "HSK 3.0 (2026) – HSK 1 Vocabulary · HSKStory";
                  url = "https://audio.hskstory.com/downloads/anki/hskstory-hsk1-anki-v11.apkg";
                }
                {
                  name = "HSK 3.0 (2026) – HSK 2 Vocabulary · HSKStory";
                  url = "https://audio.hskstory.com/downloads/anki/hskstory-hsk2-anki-v10.apkg";
                }
                {
                  name = "HSK 3.0 (2026) – HSK 3 Vocabulary · HSKStory";
                  url = "https://audio.hskstory.com/downloads/anki/hskstory-hsk3-anki-v9.apkg";
                }
                {
                  name = "HSK 3.0 (2026) – HSK 4 Vocabulary · HSKStory";
                  url = "https://audio.hskstory.com/downloads/anki/hskstory-hsk4-anki-v10.apkg";
                }
                {
                  name = "HSK 3.0 (2026) – HSK 5 Vocabulary · HSKStory";
                  url = "https://audio.hskstory.com/downloads/anki/hskstory-hsk5-anki-v8.apkg";
                }
                {
                  name = "HSK 3.0 (2026) – HSK 6 Vocabulary · HSKStory";
                  url = "https://audio.hskstory.com/downloads/anki/hskstory-hsk6-anki-v9.apkg";
                }
                {
                  name = "HSK 3.0 (2026) – HSK 7-9 Vocabulary · HSKStory";
                  url = "https://audio.hskstory.com/downloads/anki/hskstory-hsk7-9-anki-v8.apkg";
                }
              ];
              newPerDay = 50;
              pillIcon = "中文";
              # When nothing is due: "All done for <time>" over a random image from
              # ~/images/memes/study_break (click it for another).
              idleQml = "${pkgs.replaceVars ./anki-idle/Idle.qml {
                memes = "${config.home.homeDirectory}/images/memes/study_break";
              }}";
            };
          }
        ];

      bar.left = inputs.quickshell-bar.lib.defaults.bar.left ++ [ "anki" ] ++ lib.optional awake "awake";

      dashboard = {
        columns = d.columns + ankiColumns;
        width = 2 * d.width + d.gap;
        tiles = [
          {
            id = "anki";
            col = 0;
            row = 0;
            w = ankiColumns;
            h = d.rows;
          }
        ]
        ++ map (t: t // { col = t.col + ankiColumns; }) d.tiles;
      };
    };

  # `anki-bar login` (once, for AnkiWeb sync), and a font with Chinese
  # characters for the cards.
  home.packages = [
    inputs.anki-bar.packages.${pkgs.stdenv.hostPlatform.system}.helper
    pkgs.noto-fonts-cjk-sans
  ];

  # The bar's config file, which it watches and reloads live, is matugen's
  # output instead of a store file, so the bar follows the wallpaper. It
  # holds the same layout and plugins as above, plus theme.colors.
  xdg.configFile."catppuccin-bar/config.json".source = lib.mkForce (
    config.lib.file.mkOutOfStoreSymlink "${config.theme.dir}/qsbar.json"
  );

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
      bar = config.programs.catppuccinBar;
    in
    {
      # The font stays the bar's own (its sizes are tuned for it).
      input = pkgs.writeText "qsbar.json" (
        builtins.toJSON (
          inputs.quickshell-bar.lib.mkRuntimeConfig { inherit (bar) bar dashboard plugins; }
          // {
            theme.colors = colors;
          }
        )
      );
      output = "${config.theme.dir}/qsbar.json";
      atomic = true;
      # The bar watches the file; this covers a missed watch event.
      postHook = "${lib.getExe bar.finalPackage} ipc call bar reload";
    };
}
