{ config, pkgs, ... }:

{
  theme.build.extraChecks = ''
    grep -qF '@define-color subtext0 #bac2de;' $out/theme/swaync.css || fail "swaync: subtext0 should be on_surface_variant"
    grep -qF '@define-color base #1e1e2e;' $out/theme/swaync.css || fail "swaync base"
    grep -qF -e '--noti-bg: 30, 30, 46;' $out/theme/swaync.css || fail "swaync noti-bg"
  '';

  home.packages = with pkgs; [
    brightnessctl
  ];

  services.swaync = {
    enable = true;
    settings = {
      "$schema" = "/etc/xdg/swaync/configSchema.json";

      positionX = "right";
      positionY = "top";
      layer = "overlay";

      control-center-positionX = "right";
      control-center-positionY = "top";
      control-center-layer = "top";
      control-center-width = 360;
      control-center-height = -1;
      # Match Hyprland's gaps_out so the panel lines up with tiled windows.
      control-center-margin-top = config.theme.shape.gapsOut.top;
      control-center-margin-bottom = config.theme.shape.gapsOut.bottom;
      control-center-margin-right = config.theme.shape.gapsOut.right;
      control-center-margin-left = 0;

      notification-window-width = 360;
      timeout = 8;
      timeout-low = 4;
      timeout-critical = 0;

      transition-time = 200;
      hide-on-clear = false;
      hide-on-action = true;
      keyboard-shortcuts = true;
      notification-grouping = true;
      image-visibility = "when-available";
      notification-2fa-action = true;

      widgets = [
        "title"
        #"dnd"
        "mpris"
        "volume"
        "backlight"
        "notifications"
      ];

      widget-config = {
        title = {
          text = "Notifications";
          clear-all-button = true;
          button-text = "Clear All";
        };

        dnd = {
          text = "Do Not Disturb";
        };

        volume = {
          label = "󰕾";
          show-per-app = true;
          show-per-app-icon = true;
          show-per-app-label = false;
        };

        backlight = {
          label = "󰖨";
          device = "intel_backlight";
          min = 5;
        };
        mpris = {
          image-size = 64;
          image-radius = 6;
        };
      };
    };

    # swaync's default stylesheet provides the layout; the wallpaper colours
    # and ./swaync/style.css restyle it.
    style = ''
      @import url("file://${config.services.swaync.package}/etc/xdg/swaync/style.css");
    ''
    + ''
      @import url("file://${config.theme.dir}/swaync.css");
    ''
    + builtins.replaceStrings [ "@SANS@" ] [ config.theme.fonts.sans.name ] (
      builtins.readFile ./swaync/style.css
    );
  };

  theme.templates.swaync = {
    input = ./theme/templates/swaync.css;
    output = "${config.theme.dir}/swaync.css";
    postHook = "swaync-client -rs";
  };

}
