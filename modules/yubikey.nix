{ pkgs, ... }:
{
  # YubiKey (FIDO2) unlock. The host still has to opt each LUKS device in with
  # crypttabExtraOpts = [ "fido2-device=auto" ] and enroll it once:
  #   sudo systemd-cryptenroll --fido2-device=auto --fido2-with-client-pin=yes \
  #     --fido2-with-user-presence=yes /dev/disk/by-uuid/<uuid>
  # FIDO2 LUKS unlock relies on the systemd initrd, which is now the only one.

  services.pcscd.enable = true;
  services.udev.packages = [ pkgs.yubikey-personalization ];
  environment.systemPackages = with pkgs; [
    pam_u2f # pamu2fcfg, enroll with: pamu2fcfg -N > ~/.config/Yubico/u2f_keys
    yubikey-manager
  ];

  # Key (PIN + touch) OR password for every PAM service (ly via login,
  # hyprlock, sudo, polkit, ...). With the key plugged in, the first password
  # prompt asks for the key PIN.
  security.pam.u2f = {
    enable = true;
    control = "sufficient";
    settings = {
      cue = true;
      pinverification = 1;
      userpresence = 1;
    };
  };

  # hyprlock is only enabled through home-manager, so give it its own PAM
  # service instead of falling back to "other".
  security.pam.services.hyprlock = { };
}
