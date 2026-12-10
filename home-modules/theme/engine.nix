# The runtime half of the theme: a registry of matugen templates
# (theme.templates), turned into a matugen config, a Mocha fallback, the
# `theme-apply` command, an activation step and the `theme` flake check.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.theme;
  fallback = import ./fallback.nix;
  toml = pkgs.formats.toml { };

  # Hooks are best-effort: a program that isn't running must not fail a
  # wallpaper switch.
  # matugen rewrites outputs in place; an `atomic` template is rendered next to
  # its output and renamed over it, so a watcher never reads it half-written.
  mkTemplate =
    outputOf: t:
    let
      out = outputOf t.output;
      install = lib.optional t.atomic "mv -f ${lib.escapeShellArg "${out}.new"} ${lib.escapeShellArg out}";
      hooks = install ++ lib.optional (t.postHook != null) t.postHook;
    in
    {
      input_path = "${t.input}";
      output_path = if t.atomic then "${out}.new" else out;
    }
    // lib.optionalAttrs (hooks != [ ]) {
      # stdout is the palette dump (theme-apply -j), so hooks print to stderr.
      post_hook = "{ ${lib.concatStringsSep " && " hooks}; } >&2 || true";
    };

  mkConfig =
    name: outputOf: templates:
    toml.generate name {
      config.custom_colors = fallback.seeds;
      templates = lib.mapAttrs (_: mkTemplate outputOf) templates;
    };

  configFile = mkConfig "matugen-config.toml" lib.id cfg.templates;

  fallbackJson = pkgs.writeText "theme-fallback.json" (
    builtins.toJSON {
      mode = "dark";
      is_dark_mode = true;
      image = "";
      colors = lib.mapAttrs (_: color: {
        dark.color = color;
        default.color = color;
        light.color = color;
      }) fallback.roles;
    }
  );

  apply = pkgs.writeShellApplication {
    name = "theme-apply";
    runtimeInputs = [
      pkgs.matugen
      pkgs.coreutils
    ];
    text = ''
      if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
        echo "usage: theme-apply <image>" >&2
        exit 2
      fi
      dir="''${THEME_DIR:-${cfg.dir}}"
      mkdir -p "$dir"
      # -j dumps the palette, saved so a rebuild can re-render from it.
      matugen image "$1" -m dark -t ${cfg.matugen.scheme} \
        --contrast ${toString cfg.matugen.contrast} --source-color-index 0 \
        -c "''${THEME_CONFIG:-${configFile}}" -q -j hex > "$dir/palette.json.new"
      mv "$dir/palette.json.new" "$dir/palette.json"
    '';
  };

  # Run on every activation: re-renders all templates from the wallpaper's
  # saved palette, so template and layout changes apply on rebuild without
  # resetting the colours; renders Mocha until a wallpaper has been applied.
  refreshScript = pkgs.writeShellApplication {
    name = "theme-refresh";
    runtimeInputs = [
      pkgs.matugen
      pkgs.coreutils
    ];
    text = ''
      dir="''${THEME_DIR:-${cfg.dir}}"
      palette=${fallbackJson}
      if [ -s "$dir/palette.json" ]; then palette=$dir/palette.json; fi
      mkdir -p "$dir"
      matugen json "$palette" -m dark -c "''${THEME_CONFIG:-${configFile}}" -q \
        || echo "theme: rendering from $palette failed" >&2
    '';
  };

  # In the check, every output lands under $out at its path relative to
  # ~/.cache (e.g. $out/theme/kitty.conf, $out/wal/colors.json).
  checkOutput = out: "@OUT@/${lib.removePrefix "${config.xdg.cacheHome}/" out}";
  checkTemplates = cfg.templates // {
    test = {
      input = ./templates/test.txt;
      output = "${cfg.dir}/test.txt";
      postHook = "false";
      atomic = false;
    };
  };
  checkConfig = mkConfig "matugen-check.toml" checkOutput checkTemplates;

  check =
    pkgs.runCommand "theme-check"
      {
        nativeBuildInputs = [
          pkgs.matugen
          pkgs.jq
          pkgs.lua
          pkgs.gawk
          pkgs.procps
        ];
      }
      ''
        export HOME=$TMPDIR
        fail() { echo "FAIL: $*" >&2; exit 1; }
        # Extra checks can render elsewhere: sed "s|@OUT@|<dir>|g" "$checkConfigTmpl".
        checkConfigTmpl=${checkConfig}
        sed "s|@OUT@|$out|g" "$checkConfigTmpl" > cfg.toml
        mkdir -p $out

        # Every registered template renders from the fallback. The test
        # template's hook is `false`; it must not fail the render.
        matugen json ${fallbackJson} -m dark -c cfg.toml -q || fail "fallback render (or a failing hook) failed"
        [ "$(cat $out/theme/test.txt)" = "#1e1e2e #f38ba8" ] || fail "test.txt: $(cat $out/theme/test.txt)"

        # theme-apply saves the wallpaper's palette next to the outputs.
        img=$TMPDIR/wall.png
        echo iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVQI12M0CDjAwMDAxMDAwMDAAAAOmgFEJsYvbQAAAABJRU5ErkJggg== | base64 -d > $img
        THEME_DIR=$TMPDIR/g THEME_CONFIG=cfg.toml ${lib.getExe apply} $img || fail "theme-apply failed"
        jq -e '.colors.primary' $TMPDIR/g/palette.json >/dev/null || fail "theme-apply did not save palette.json"
        wallpaperText=$(cat $out/theme/test.txt)
        [ "$wallpaperText" != "#1e1e2e #f38ba8" ] || fail "theme-apply rendered Mocha, not the wallpaper"

        # A rebuild re-renders every template from the saved palette (so template
        # and layout changes apply) instead of resetting to Mocha...
        rm $out/theme/test.txt
        THEME_DIR=$TMPDIR/g THEME_CONFIG=cfg.toml ${lib.getExe refreshScript}
        [ "$(cat $out/theme/test.txt)" = "$wallpaperText" ] || fail "rebuild did not keep the wallpaper palette: $(cat $out/theme/test.txt)"
        # ...and renders Mocha when no palette has been saved yet.
        rm $out/theme/test.txt
        THEME_DIR=$TMPDIR/empty THEME_CONFIG=cfg.toml ${lib.getExe refreshScript}
        [ "$(cat $out/theme/test.txt)" = "#1e1e2e #f38ba8" ] || fail "no palette: expected Mocha, got $(cat $out/theme/test.txt)"
        # The re-rendered outputs are restored for the extra checks below.
        matugen json ${fallbackJson} -m dark -c cfg.toml -q

        ${cfg.build.extraChecks}
      '';
in
{
  options.theme = {
    templates = mkOption {
      default = { };
      description = "matugen templates, registered by the modules that consume them.";
      type = types.attrsOf (
        types.submodule {
          options = {
            input = mkOption { type = types.path; };
            output = mkOption {
              type = types.str;
              description = "Absolute output path, usually under theme.dir.";
            };
            postHook = mkOption {
              type = types.nullOr types.str;
              default = null;
              description = "Reload command run after rendering; failures are ignored.";
            };
            atomic = mkOption {
              type = types.bool;
              default = false;
              description = "Replace the output by renaming, for files a program watches.";
            };
          };
        }
      );
    };

    build = {
      config = mkOption {
        type = types.path;
        readOnly = true;
        default = configFile;
      };
      fallbackJson = mkOption {
        type = types.path;
        readOnly = true;
        default = fallbackJson;
      };
      apply = mkOption {
        type = types.package;
        readOnly = true;
        default = apply;
      };
      refreshScript = mkOption {
        type = types.package;
        readOnly = true;
        default = refreshScript;
      };
      extraChecks = mkOption {
        type = types.lines;
        default = "";
        description = "Shell assertions appended to the check, run after the fallback render ($out holds the outputs).";
      };
      check = mkOption {
        type = types.package;
        readOnly = true;
        default = check;
      };
    };
  };

  config = {
    home.packages = [ apply ];
    xdg.configFile."matugen/config.toml".source = configFile;
    home.activation.themeRefresh = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${lib.getExe refreshScript} || true
    '';
  };
}
