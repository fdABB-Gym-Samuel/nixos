# Cycles the wallpaper on one monitor through hyprpaper, and with --primary
# re-themes the desktop from it (theme-apply).
#   theme-wallpaper <monitor> [--current] [--primary]
#   --current: reload the monitor's last wallpaper instead of the next one.
# WALLPAPER_DIR and THEME_APPLY override the defaults (used by the check).
{ pkgs, wallpaperDir }:
pkgs.writeShellApplication {
  name = "theme-wallpaper";
  # hyprctl and theme-apply come from the session's PATH.
  runtimeInputs = with pkgs; [
    coreutils
    findutils
    gawk
    gnugrep
    procps
  ];
  text = ''
    WALLPAPER_DIR="''${WALLPAPER_DIR:-${wallpaperDir}}"
    THEME_APPLY="''${THEME_APPLY:-theme-apply}"
    STATE_DIR="$HOME/.cache/hyprpaper"

    RELOAD_CURRENT=false
    PRIMARY=false
    MONITOR=""
    for arg in "$@"; do
      case "$arg" in
        --current) RELOAD_CURRENT=true ;;
        --primary) PRIMARY=true ;;
        *) MONITOR="$arg" ;;
      esac
    done
    if [ -z "$MONITOR" ]; then
      echo "usage: theme-wallpaper <monitor> [--current] [--primary]" >&2
      exit 2
    fi

    mapfile -t WALLPAPERS < <(find "$WALLPAPER_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) 2>/dev/null | sort)
    if [ ''${#WALLPAPERS[@]} -eq 0 ]; then
      echo "No wallpapers found in $WALLPAPER_DIR; leaving the wallpaper and theme alone"
      exit 0
    fi

    if ! pgrep -x hyprpaper >/dev/null; then
      echo "hyprpaper is not running, starting it"
      hyprctl dispatch exec hyprpaper
      sleep 1
    fi

    if ! hyprctl monitors | grep -q "^Monitor $MONITOR "; then
      echo "Error: Monitor $MONITOR not found. Available monitors:" >&2
      hyprctl monitors | grep "^Monitor" | awk '{print $2}' >&2
      exit 1
    fi

    mkdir -p "$STATE_DIR"
    STATE_FILE="$STATE_DIR/current_$MONITOR"
    CURRENT=""
    [ -f "$STATE_FILE" ] && CURRENT=$(cat "$STATE_FILE")

    if [ "$RELOAD_CURRENT" = true ]; then
      if [ -n "$CURRENT" ] && [ -f "$CURRENT" ]; then
        NEXT="$CURRENT"
      else
        NEXT="''${WALLPAPERS[0]}"
      fi
    else
      INDEX=-1
      for i in "''${!WALLPAPERS[@]}"; do
        if [ "''${WALLPAPERS[$i]}" = "$CURRENT" ]; then
          INDEX=$i
          break
        fi
      done
      NEXT="''${WALLPAPERS[$(((INDEX + 1) % ''${#WALLPAPERS[@]}))]}"
    fi

    hyprctl hyprpaper preload "$NEXT"
    hyprctl hyprpaper wallpaper "$MONITOR,$NEXT"
    if [ "$RELOAD_CURRENT" = false ] && [ -n "$CURRENT" ] && [ "$CURRENT" != "$NEXT" ]; then
      hyprctl hyprpaper unload "$CURRENT"
    fi
    echo "$NEXT" >"$STATE_FILE"
    echo "Set $MONITOR to: $NEXT"

    if [ "$PRIMARY" = true ]; then
      "$THEME_APPLY" "$NEXT" || echo "theme-apply failed for $NEXT" >&2
    fi
  '';
}
