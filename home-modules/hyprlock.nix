{
  config,
  pkgs,
  ...
}:
{
  theme.build.extraChecks = ''
    grep -qF '$primary = rgb(cba6f7)' $out/theme/hyprlock.conf || fail "hyprlock primary"
  '';

  programs.hyprlock.enable = true;

  theme.templates.hyprlock = {
    input = ./theme/templates/hyprlock.conf;
    output = "${config.theme.dir}/hyprlock.conf";
  };

  programs.hyprlock.settings = {
    # Defines $surface, $on_surface, $primary, ... from the wallpaper.
    source = "${config.theme.dir}/hyprlock.conf";

    input-field = {
      monitor = "";
      size = "10%, 3%";
      outline_thickness = 3;
      inner_color = "$surface_a";
      outer_color = "$on_surface_a $surface_a 45deg";
      check_color = "rgba(00ff9900) rgba(ff663300) 120deg";
      fail_color = "rgba(ff6633ee) rgba(ff0066ee) 40deg";
      fade_on_empty = "false";
      font_color = "$on_surface";
      rounding = "full";
      position = "0, -100";
      halign = "center";
      valign = "center";
    };
    label = [
      {
        monitor = "";
        size = "40% 60%";
        text = "$TIME";
        color = "$on_surface";
        font_size = 96;
        font_family = config.theme.fonts.mono.name;
        position = "0, 300";
      }
      {
        monitor = "";
        size = "20% 10%";
        text = "Log in as $USER:";
        font_size = 18;
        position = "0, -30";
        color = "$on_surface";
      }
    ];
    background = {
      monitor = "";
      path = "screenshot";
      blur_passes = 4;
      blur_size = 2;
    };
  };
}
