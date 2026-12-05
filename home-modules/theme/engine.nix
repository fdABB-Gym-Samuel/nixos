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
  mkTemplate =
    outputOf: t:
    {
      input_path = "${t.input}";
      output_path = outputOf t.output;
    }
    // lib.optionalAttrs (t.postHook != null) { post_hook = "${t.postHook} || true"; };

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
      realpath -- "$1" > "$dir/wallpaper"
      exec matugen image "$1" -m dark -t ${cfg.matugen.scheme} \
        --contrast ${toString cfg.matugen.contrast} --source-color-index 0 \
        -c "''${THEME_CONFIG:-${configFile}}" -q
    '';
  };

  # Renders the Mocha fallback unless a palette already exists, so a rebuild
  # never resets the wallpaper's colours.
  fallbackScript = pkgs.writeShellApplication {
    name = "theme-fallback";
    runtimeInputs = [
      pkgs.matugen
      pkgs.coreutils
    ];
    text = ''
      dir="''${THEME_DIR:-${cfg.dir}}"
      [ -e "$dir/kitty.conf" ] && exit 0
      mkdir -p "$dir"
      matugen json ${fallbackJson} -m dark -c "''${THEME_CONFIG:-${configFile}}" -q \
        || echo "theme: fallback render failed" >&2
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

        # The activation fallback renders into an empty theme dir...
        rm $out/theme/test.txt
        THEME_DIR=$TMPDIR/g THEME_CONFIG=cfg.toml ${lib.getExe fallbackScript}
        [ -e $out/theme/test.txt ] || fail "fallback script did not render into an empty dir"
        # ...and leaves an existing palette alone.
        rm $out/theme/test.txt
        echo MARKER > $TMPDIR/g/kitty.conf
        THEME_DIR=$TMPDIR/g THEME_CONFIG=cfg.toml ${lib.getExe fallbackScript}
        [ ! -e $out/theme/test.txt ] || fail "fallback script re-rendered over an existing palette"
        [ "$(cat $TMPDIR/g/kitty.conf)" = MARKER ] || fail "kitty.conf was overwritten"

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
      fallbackScript = mkOption {
        type = types.package;
        readOnly = true;
        default = fallbackScript;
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
    home.activation.themeFallback = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${lib.getExe fallbackScript} || true
    '';
  };
}
