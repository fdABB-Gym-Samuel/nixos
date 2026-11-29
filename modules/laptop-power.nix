{ ... }:
{
  # Battery life: CPU energy profiles, Intel thermal management, and powertop's
  # device-level tunings (runtime PM, USB autosuspend, ...) applied at boot.
  services.power-profiles-daemon.enable = true;
  services.thermald.enable = true;
  powerManagement.powertop.enable = true;

  # Idle handling for every home-manager user on the host: dim, lock,
  # screen off, then suspend.
  home-manager.sharedModules = [
    (
      { pkgs, lib, ... }:
      let
        # Toggles awake mode, which holds a logind inhibitor that blocks
        # suspend/hibernate and makes closing the lid do nothing. Dimming,
        # locking and screen-off still happen as usual.
        awake-mode = pkgs.writeShellApplication {
          name = "awake-mode";
          runtimeInputs = [ pkgs.libnotify ];
          text = ''
            if systemctl --user is-active --quiet awake-mode.service; then
              systemctl --user stop awake-mode.service
              notify-send -a "Awake mode" "Awake mode off" "Idle suspend and lid suspend are back on."
            else
              systemctl --user start awake-mode.service
              notify-send -a "Awake mode" "Awake mode on" "Won't suspend on idle or when the lid is closed."
            fi
          '';
        };
      in
      {
        home.packages = [ awake-mode ];

        systemd.user.services.awake-mode = {
          Unit.Description = "Block suspend and lid-close handling";
          Service.ExecStart = "${pkgs.systemd}/bin/systemd-inhibit --what=sleep:handle-lid-switch --who=awake-mode --why='Awake mode' --mode=block ${pkgs.coreutils}/bin/sleep infinity";
        };

        wayland.windowManager.hyprland.settings.bind = [
          {
            _args = [
              "SUPER + A"
              (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("awake-mode")'')
            ];
          }
        ];
      }
    )
    {
      services.hypridle = {
        enable = true;
        settings = {
          general = {
            lock_cmd = "pidof hyprlock || hyprlock";
            before_sleep_cmd = "loginctl lock-session";
            after_sleep_cmd = "hyprctl dispatch dpms on";
          };
          listener = [
            {
              timeout = 150;
              on-timeout = "brightnessctl -s set 10%";
              on-resume = "brightnessctl -r";
            }
            {
              timeout = 300;
              on-timeout = "loginctl lock-session";
            }
            {
              timeout = 330;
              on-timeout = "hyprctl dispatch dpms off";
              on-resume = "hyprctl dispatch dpms on";
            }
            {
              timeout = 900;
              on-timeout = "systemctl suspend";
            }
          ];
        };
      };
    }
  ];
}
