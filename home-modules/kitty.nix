{
  config,
  lib,
  pkgs,
  ...
}:
{
  theme.build.extraChecks = ''
    # The reload hook reaches kitty under its real process name: nixpkgs'
    # wrapper runs it as .kitty-wrapped.
    cp $(command -v bash) $TMPDIR/.kitty-wrapped
    $TMPDIR/.kitty-wrapped -c "sleep 30; :" & kpid=$!
    sleep 0.5
    kill -0 $kpid 2>/dev/null || fail "kitty test: stand-in process did not start"
    sh -c ${lib.escapeShellArg config.theme.templates.kitty.postHook} || true
    sleep 0.5
    if kill -0 $kpid 2>/dev/null; then kill $kpid; fail "kitty hook did not signal .kitty-wrapped"; fi

    # kitty: fallback renders Mocha.
    grep -qx 'background #1e1e2e' $out/theme/kitty.conf || fail "kitty background"
    grep -qx 'foreground #cdd6f4' $out/theme/kitty.conf || fail "kitty foreground"
    grep -qx 'color1 #f38ba8' $out/theme/kitty.conf || fail "kitty color1"

    # kitty: a grey wallpaper still gives distinct red/green/yellow, red-ish red.
    sed "s|@OUT@|$TMPDIR/grey|g" "$checkConfigTmpl" > grey.toml
    matugen color hex "#808080" -m dark -c grey.toml -q
    k=$TMPDIR/grey/theme/kitty.conf
    c1=$(awk '$1 == "color1" { print $2 }' $k)
    c2=$(awk '$1 == "color2" { print $2 }' $k)
    c3=$(awk '$1 == "color3" { print $2 }' $k)
    [ -n "$c1" ] && [ "$c1" != "$c2" ] && [ "$c2" != "$c3" ] && [ "$c1" != "$c3" ] \
      || fail "grey: ANSI colours not distinct ($c1 $c2 $c3)"
    h=$(echo "$c1" | awk -f ${./theme/hue.awk})
    { [ "$h" -ge 0 ] && { [ "$h" -lt 30 ] || [ "$h" -gt 330 ]; }; } || fail "grey: color1 $c1 hue $h is not red"
  '';

  programs.kitty.enable = true;

  programs.kitty = {
    settings = {
      font_family = config.theme.fonts.mono.name;

      wayland_titlebar_color = "system";
      macos_titlebar_color = "system";

      background_opacity = config.theme.shape.opacity.terminal;
      background_blur = 0;

      active_tab_font_style = "bold";
      inactive_tab_font_style = "normal";

      tab_separator = "' .:|:. '";
      tab_bar_align = "center";
      tab_bar_style = "separator";
    };

    # Colours come from the wallpaper (home-modules/theme). HM writes settings
    # at mkOrder 540, so the include lands last and wins.
    extraConfig = lib.mkAfter "include ${config.theme.dir}/kitty.conf";
  };

  theme.templates.kitty = {
    input = ./theme/templates/kitty.conf;
    output = "${config.theme.dir}/kitty.conf";
    # nixpkgs' wrapper runs kitty as .kitty-wrapped; SIGUSR1 reloads its config.
    postHook = "${lib.getExe' pkgs.procps "pkill"} -USR1 -u \"$(id -u)\" -x 'kitty|\\.kitty-wrapped'";
  };
}
