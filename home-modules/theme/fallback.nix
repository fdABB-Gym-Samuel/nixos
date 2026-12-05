# Catppuccin Mocha as matugen roles: rendered through the real templates when
# no wallpaper palette exists yet. A template using a role missing here makes
# the `theme` flake check fail.
let
  accents = {
    rosewater = "#f5e0dc";
    flamingo = "#f2cdcd";
    pink = "#f5c2e7";
    mauve = "#cba6f7";
    red = "#f38ba8";
    maroon = "#eba0ac";
    peach = "#fab387";
    yellow = "#f9e2af";
    green = "#a6e3a1";
    teal = "#94e2d5";
    sky = "#89dceb";
    sapphire = "#74c7ec";
    blue = "#89b4fa";
    lavender = "#b4befe";
  };
in
{
  # Seeds for matugen's custom_colors, which shifts them toward the
  # wallpaper and then takes a pastel tone. Mocha's red is already pinkish
  # and turns pink after that, so red is seeded from Latte's truer red.
  seeds = accents // {
    red = "#e64553";
  };

  roles = accents // {
    surface_container_lowest = "#11111b";
    surface_container_low = "#181825";
    surface_dim = "#181825";
    surface = "#1e1e2e";
    background = "#1e1e2e";
    surface_container = "#313244";
    surface_container_high = "#45475a";
    outline_variant = "#45475a";
    surface_variant = "#45475a";
    surface_container_highest = "#585b70";
    surface_bright = "#585b70";
    outline = "#6c7086";
    on_surface = "#cdd6f4";
    on_background = "#cdd6f4";
    on_surface_variant = "#bac2de";
    primary = "#cba6f7";
    source_color = "#cba6f7";
    secondary = "#b4befe";
    tertiary = "#f5c2e7";
    error = "#f38ba8";
    on_primary = "#11111b";
    on_secondary = "#11111b";
    on_tertiary = "#11111b";
    on_error = "#11111b";
  };
}
