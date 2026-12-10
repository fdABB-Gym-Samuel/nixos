{
  config,
  pkgs,
  lib,
  osConfig,
  ...
}:
let
  inherit (lib.generators) mkLuaInline;

  # The hyprland config is shared across hosts, so the monitor layout is
  # selected per-host from the NixOS hostname. `wallpaperMonitor` is the primary
  # display the wallpaper-cycle keybind acts on; `wallpaperMonitorSecondary` is
  # the optional second display (null on single-monitor hosts).
  hostMonitors = {
    nixpix = {
      monitors = [
        # Primary: MSI MAG272CQR (2560x1440@164.8Hz) at the origin.
        {
          output = "DP-3";
          mode = "2560x1440@164.80";
          position = "0x0";
          scale = 1;
        }
        # Secondary: MSI MAG241CR (1920x1080) to the right, tops aligned (y=0).
        {
          output = "HDMI-A-1";
          mode = "1920x1080@144";
          position = "2560x0";
          scale = 1;
        }
      ];
      wallpaperMonitor = "DP-3";
      wallpaperMonitorSecondary = "HDMI-A-1";
    };
    blizzard = {
      monitors = [
        {
          output = "eDP-1";
          mode = "preferred";
          position = "0x0";
          scale = 0.83;
        }
      ];
      wallpaperMonitor = "eDP-1";
      wallpaperMonitorSecondary = null;
    };
    kunlun = {
      monitors = [
        {
          output = "eDP-1";
          mode = "preferred";
          position = "0x0";
          scale = 1;
        }
      ];
      wallpaperMonitor = "eDP-1";
      wallpaperMonitorSecondary = null;
    };
  };
  host = hostMonitors.${osConfig.networking.hostName};
  multiMonitor = host.wallpaperMonitorSecondary != null;

  mainMod = "SUPER";
  terminal = "kitty";
  browser = "firefox";
  fileManager = "nemo";
  menu = "wofi --show drun";
  office = "onlyoffice-desktopeditors";
  editorConf = "code ~/projects/dotfiles";
  music = "spotify";
  signal = "signal-desktop";
  lock = "hyprlock";
  vpn = "protonvpn-app";

  wallpaper = import ./theme/wallpaper.nix {
    inherit pkgs;
    inherit (config.theme) wallpaperDir;
  };
  wallpaperScript = lib.getExe wallpaper;

  # Renders a Nix string as a quoted, escaped Lua string literal.
  luaStr = lib.generators.toLua { };

  # hl.bind(keys, dispatcher[, opts]); the dispatcher is a raw Lua expression.
  mkBind = keys: dispatcher: {
    _args = [
      keys
      (mkLuaInline dispatcher)
    ];
  };
  mkBindWith = opts: keys: dispatcher: {
    _args = [
      keys
      (mkLuaInline dispatcher)
      opts
    ];
  };
  exec = cmd: "hl.dsp.exec_cmd(${luaStr cmd})";

  # Old bindel/bindl flags: e = repeating, l = locked (works on the lockscreen).
  mkBindel = mkBindWith {
    repeating = true;
    locked = true;
  };
  mkBindl = mkBindWith { locked = true; };
  # Old bindm: mouse-drag binds.
  mkBindm = mkBindWith { mouse = true; };

  # Keypad keys for workspaces 1-10, in workspace order.
  kpKeys = [
    "KP_End"
    "KP_Down"
    "KP_Next"
    "KP_Left"
    "KP_Begin"
    "KP_Right"
    "KP_Home"
    "KP_Up"
    "KP_Prior"
    "KP_Insert"
  ];

  # mainMod + [0-9 / keypad digit] focuses workspace 1-10,
  # with SHIFT it moves the active window there instead.
  workspaceBinds = lib.concatLists (
    map (
      i:
      let
        num = toString (lib.mod i 10);
        kp = builtins.elemAt kpKeys (i - 1);
        ws = toString i;
      in
      [
        (mkBind "${mainMod} + ${num}" "hl.dsp.focus({ workspace = ${ws} })")
        (mkBind "${mainMod} + ${kp}" "hl.dsp.focus({ workspace = ${ws} })")
        (mkBind "${mainMod} + SHIFT + ${num}" "hl.dsp.window.move({ workspace = ${ws} })")
        (mkBind "${mainMod} + SHIFT + ${kp}" "hl.dsp.window.move({ workspace = ${ws} })")
      ]
    ) (lib.range 1 10)
  );

  # grim won't create missing directories, so make sure the target exists.
  screenshotDir = "${config.xdg.userDirs.pictures}/screenshots";
  screenshotCmd = ''mkdir -p "${screenshotDir}" && FILE="${screenshotDir}/$(date +%Y-%m-%d_%H:%M:%S).png" && grim -g "$(slurp)" "$FILE" && wl-copy < "$FILE" && notify-send -i "$FILE" "Screenshot" "Saved to $FILE"'';

  startupCommands = [
    "${wallpaperScript} ${host.wallpaperMonitor} --current --primary"
  ]
  # On multi-monitor hosts, also set the secondary monitor's wallpaper at startup.
  ++ lib.optional multiMonitor "${wallpaperScript} ${host.wallpaperMonitorSecondary} --current"
  ++ [
    vpn
    # Chinese (Pinyin) input method daemon; toggle with Ctrl+Space.
    "fcitx5 -d --replace"
    "catppuccin-bar"
  ];
in
{
  theme.build.extraChecks = ''
    # Reloading only the config: a full reload re-applies monitor modes.
    grep -qF 'hyprctl reload config-only' ${config.theme.build.config} || fail "hyprland hook should be config-only"
    # Hyprland: the border file is a Lua table with Mocha's mauve.
    grep -q 'rgba(cba6f7ff)' $out/theme/hyprland.lua || fail "hyprland.lua active border"
    F=$out/theme/hyprland.lua lua -e "local c = dofile(os.getenv('F')); assert(c.active_border and c.inactive_border)" \
      || fail "hyprland.lua is not a Lua table with both borders"

    # Wallpaper script, against stubbed hyprctl and theme-apply.
    # The stub behaves like Hyprland 0.57 with hyprpaper 0.8: `hyprctl hyprpaper`
    # only accepts `wallpaper`; the old preload/unload requests fail.
    mkdir -p stub; log=$TMPDIR/apply.log; : > $log; hplog=$TMPDIR/hyprpaper.log; : > $hplog
    cat > stub/hyprctl <<EOF
    #!/bin/sh
    case "\$1 \$2" in
      "monitors "*) echo "Monitor eDP-1 (ID 0):" ;;
      "hyprpaper wallpaper") echo "\$3" >> $hplog ;;
      "hyprpaper "*) echo "invalid hyprpaper request" >&2; exit 1 ;;
    esac
    exit 0
    EOF
    printf '#!/bin/sh\necho "$#:$1" >> %s\n' "$log" > stub/theme-apply
    chmod +x stub/*
    export PATH=$PWD/stub:$PATH THEME_APPLY=$PWD/stub/theme-apply
    run() { WALLPAPER_DIR="$1" HOME=$TMPDIR/h ${lib.getExe wallpaper} "''${@:2}"; }

    # An empty wallpaper folder exits cleanly and leaves the palette alone.
    mkdir -p empty
    run $PWD/empty eDP-1 --primary || fail "wallpaper: empty folder did not exit 0"
    [ ! -s $log ] || fail "wallpaper: theme-apply ran for an empty folder"

    # A name with a space and a quote reaches theme-apply as one argument.
    mkdir -p walls; touch "walls/my wall'paper.png"
    run $PWD/walls eDP-1 --current || fail "wallpaper: --current failed"
    [ ! -s $log ] || fail "wallpaper: theme-apply ran without --primary"
    run $PWD/walls eDP-1 --current --primary || fail "wallpaper: --primary failed"
    [ "$(cat $log)" = "1:$PWD/walls/my wall'paper.png" ] || fail "wallpaper: theme-apply got: $(cat $log)"
    [ "$(tail -1 $hplog)" = "eDP-1,$PWD/walls/my wall'paper.png" ] || fail "wallpaper: hyprpaper not set (log: $(cat $hplog))"

    # Cycling (no --current) moves on to the next wallpaper and sets it.
    touch walls/b.png
    run $PWD/walls eDP-1 || fail "wallpaper: cycling failed"
    [ "$(tail -1 $hplog)" = "eDP-1,$PWD/walls/b.png" ] || fail "wallpaper: cycling set: $(tail -1 $hplog)"
  '';

  home.packages = with pkgs; [
    libnotify
    wl-clipboard
    grim
    slurp
    playerctl
    brightnessctl
  ];
  wayland.windowManager.hyprland.enable = true;
  wayland.windowManager.hyprland.configType = "lua";
  wayland.windowManager.hyprland.settings = {
    monitor = map (m: { _args = [ m ]; }) host.monitors;

    # signal-desktop's nixpkgs wrapper no longer handles NIXOS_OZONE_WL;
    # Electron >= 28 reads this variable natively instead. Without it Electron
    # apps run under XWayland and their content doesn't track the tiled window
    # size on fractionally scaled monitors.
    env = [
      {
        _args = [
          "ELECTRON_OZONE_PLATFORM_HINT"
          "auto"
        ];
      }
      {
        _args = [
          "NIXOS_OZONE_WL"
          "1"
        ];
      }
    ];

    # exec-once equivalent: run once when hyprland starts.
    on = {
      _args = [
        "hyprland.start"
        (mkLuaInline (
          "function()\n"
          + lib.concatMapStrings (cmd: "  hl.exec_cmd(${luaStr cmd})\n") startupCommands
          + "end"
        ))
      ];
    };

    config = {
      general = {
        gaps_in = config.theme.shape.gapsIn;
        gaps_out = config.theme.shape.gapsOut;
        border_size = config.theme.shape.borderSize;

        # Fallback until the generated colours load (see extraConfig below).
        col = {
          active_border = "rgba(780fadff)";
          inactive_border = "rgba(31297a55)";
        };

        resize_on_border = false;

        allow_tearing = false;

        layout = "dwindle";
      };

      decoration = {
        rounding = config.theme.shape.rounding;
        rounding_power = 10;

        active_opacity = 1;
        inactive_opacity = 1;

        shadow = {
          enabled = false;
          range = 4;
          render_power = 3;
          color = "rgba(1a1a1aee)";
        };

        blur = {
          enabled = true;
          size = 2;
          passes = 3;

          vibrancy = 0.1696;
        };
      };

      dwindle = {
        preserve_split = true;
      };

      master = {
        new_status = "master";
      };

      misc = {
        force_default_wallpaper = -1;
        disable_hyprland_logo = true;
        disable_splash_rendering = true;
      };

      cursor = {
        inactive_timeout = 5;
      };

      # Render remaining XWayland apps (e.g. steam) at scale 1 so their content
      # matches the window size on fractionally scaled monitors.
      xwayland = {
        force_zero_scaling = true;
      };

      input = {
        kb_layout = "se";
        kb_variant = "nodeadkeys";

        follow_mouse = 1;

        sensitivity = 0;

        touchpad = {
          natural_scroll = true;
        };
      };
    };

    device = {
      name = "epic-mouse-v1";
      sensitivity = -0.5;
    };

    bind = [
      (mkBind "${mainMod} + T" (exec terminal))
      (mkBind "${mainMod} + B" (exec browser))
      (mkBind "${mainMod} + F" (exec fileManager))
      (mkBind "${mainMod} + Return" (exec menu))
      (mkBind "${mainMod} + N" (exec "swaync-client -t -sw"))
      (mkBind "${mainMod} + G" (exec "steam"))
      (mkBind "${mainMod} + S" (exec music))
      (mkBind "${mainMod} + P" (exec signal))
      (mkBind "${mainMod} + O" (exec office))
      (mkBind "${mainMod} + L" (exec lock))
      # Anki review window (anki-bar plugin in the bar).
      (mkBind "${mainMod} + C" (exec "catppuccin-bar ipc call anki toggle"))
      (mkBind "${mainMod} + SHIFT + C" (exec editorConf))
      (mkBind "${mainMod} + X" "hl.dsp.window.close()")
      (mkBind "${mainMod} + SHIFT + ALT + CTRL + M" "hl.dsp.exit()")
      (mkBind "${mainMod} + I" (exec vpn))

      (mkBind "${mainMod} + SHIFT + S" (exec screenshotCmd))

      (mkBind "${mainMod} + V" ''hl.dsp.window.float({ action = "toggle" })'')
      (mkBind "${mainMod} + R" (exec menu))
      (mkBind "${mainMod} + J" ''hl.dsp.layout("togglesplit")'')
      (mkBind "${mainMod} + M" ''hl.dsp.workspace.toggle_special("minimize")'')
      (mkBind "${mainMod} + SHIFT + M" ''hl.dsp.window.move({ workspace = "special:minimize" })'')

      (mkBind "${mainMod} + left" ''hl.dsp.focus({ direction = "left" })'')
      (mkBind "${mainMod} + right" ''hl.dsp.focus({ direction = "right" })'')
      (mkBind "${mainMod} + up" ''hl.dsp.focus({ direction = "up" })'')
      (mkBind "${mainMod} + down" ''hl.dsp.focus({ direction = "down" })'')

      (mkBind "SHIFT + CTRL + ALT + Right" (exec "${wallpaperScript} ${host.wallpaperMonitor} --primary"))

      (mkBind "${mainMod} + mouse_down" ''hl.dsp.focus({ workspace = "e+1" })'')
      (mkBind "${mainMod} + mouse_up" ''hl.dsp.focus({ workspace = "e-1" })'')

      # Old bindm section: move/resize windows by dragging with the mouse.
      (mkBindm "${mainMod} + mouse:272" "hl.dsp.window.drag()")
      (mkBindm "${mainMod} + mouse:273" "hl.dsp.window.resize()")
      (mkBindm "${mainMod} + SHIFT + mouse:272" "hl.dsp.window.resize()")

      # Old bindel section: repeat while held, work on the lockscreen.
      (mkBindel "XF86AudioRaiseVolume" (exec "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"))
      (mkBindel "XF86AudioLowerVolume" (exec "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))
      (mkBindel "XF86AudioMute" (exec "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
      (mkBindel "XF86AudioMicMute" (exec "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"))
      (mkBindel "XF86MonBrightnessUp" (exec "brightnessctl -e4 -n0 set 5%+"))
      (mkBindel "XF86MonBrightnessDown" (exec "brightnessctl -e4 -n0 set 5%-"))

      # Old bindl section: work on the lockscreen.
      (mkBindl "XF86AudioNext" (exec "playerctl next"))
      (mkBindl "XF86AudioPause" (exec "playerctl play-pause"))
      (mkBindl "XF86AudioPlay" (exec "playerctl play-pause"))
      (mkBindl "XF86AudioPrev" (exec "playerctl previous"))
    ]
    ++ workspaceBinds
    # On multi-monitor hosts, the same shortcut without SHIFT cycles the
    # wallpaper on the secondary monitor.
    ++ lib.optional multiMonitor (
      mkBind "CTRL + ALT + Right" (exec "${wallpaperScript} ${host.wallpaperMonitorSecondary}")
    )
    # Multi-monitor only: move the current workspace to the monitor left/right.
    ++ lib.optionals multiMonitor [
      (mkBind "${mainMod} + SHIFT + left" ''hl.dsp.workspace.move({ monitor = "l" })'')
      (mkBind "${mainMod} + SHIFT + right" ''hl.dsp.workspace.move({ monitor = "r" })'')
    ];

    window_rule = [
      {
        name = "suppress-maximize";
        match.class = ".*";
        suppress_event = "maximize";
      }

      # Fix dragging issues with empty XWayland floating windows.
      {
        name = "xwayland-no-focus";
        match = {
          class = "^$";
          title = "^$";
          xwayland = true;
          float = true;
          fullscreen = false;
          pin = false;
        };
        no_focus = true;
      }

      {
        name = "ws-editor";
        match.class = "(?i)code";
        workspace = "1";
      }
      {
        name = "ws-browser";
        match.class = browser;
        workspace = "2";
      }
      {
        name = "ws-terminal";
        match.class = terminal;
        workspace = "3";
      }

      {
        name = "ws-office";
        match.class = "ONLYOFFICE";
        workspace = "4";
      }

      {
        name = "ws-steam";
        match.class = "steam";
        workspace = "5";
      }

      {
        name = "ws-cs2";
        match.class = "cs2";
        workspace = "5";
        fullscreen = true;
      }

      {
        name = "ws-music";
        match.class = "Spotify";
        workspace = "6";
      }

      {
        name = "ws-gimp";
        match.class = "gimp";
        workspace = "7";
      }
      {
        name = "ws-office-lower";
        match.class = "onlyoffice";
        workspace = "7";
      }

      {
        name = "ws-files";
        match.class = fileManager;
        workspace = "8";
      }
      {
        name = "ws-signal";
        match.class = "(?i)signal(-desktop)?";
        workspace = "9";
      }

      {
        name = "vpn-minimized";
        match.class = "proton.vpn.app.gtk";
        workspace = "special:minimize silent";
      }
    ];
  };

  theme.templates.hyprland = {
    input = ./theme/templates/hyprland.lua;
    output = "${config.theme.dir}/hyprland.lua";
    postHook = "hyprctl reload config-only";
  };

  # Border colours from the wallpaper, applied over the Nix fallback above.
  wayland.windowManager.hyprland.extraConfig = ''
    local ok, c = pcall(dofile, "${config.theme.dir}/hyprland.lua")
    if ok and type(c) == "table" then
      hl.config({ general = { col = c } })
    end
  '';

  services.hyprpaper.enable = true;
  services.hyprpaper.settings.splash = false;
  programs.hyprlock.enable = true;
}
