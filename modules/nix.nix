{ pkgs, ... }:
{
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
    "pipe-operators"
    # Required by cargo-schnee (used by depot packages).
    "ca-derivations"
    "dynamic-derivations"
    "recursive-nix"
  ];
  nix.settings.extra-system-features = [ "recursive-nix" ];

  # Keep the store from filling the disk.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  nix.optimise.automatic = true;
}
