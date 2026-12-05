# Prints the HSL hue (0-360) of a #rrggbb colour given as $1.
function hex(s) { return index("0123456789abcdef", tolower(s)) - 1 }
function byte(s, i) { return hex(substr(s, i, 1)) * 16 + hex(substr(s, i + 1, 1)) }
{
  c = $1; sub(/^#/, "", c)
  r = byte(c, 1) / 255; g = byte(c, 3) / 255; b = byte(c, 5) / 255
  mx = r; if (g > mx) mx = g; if (b > mx) mx = b
  mn = r; if (g < mn) mn = g; if (b < mn) mn = b
  d = mx - mn
  if (d == 0) { print -1; next }
  if (mx == r) h = 60 * (((g - b) / d) % 6)
  else if (mx == g) h = 60 * ((b - r) / d + 2)
  else h = 60 * ((r - g) / d + 4)
  if (h < 0) h += 360
  printf "%d\n", h
}
