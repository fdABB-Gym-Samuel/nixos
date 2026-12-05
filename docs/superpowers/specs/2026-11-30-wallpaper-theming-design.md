# Wallpaper-driven theming

## Intent

Theming is copied by hand into many files today. The Catppuccin Mocha hex
values are hardcoded in `home-modules/kitty.nix`, `hyprlock.nix`, the
Hyprland borders in `hyprland.nix`, `swaync/style.css`, `firefox/mocha.css`,
and the qsbar `CatppuccinBar/Theme.qml`. Fonts, cursor and icons each live in
their own module.

The goal is:

- **one place in Nix** that defines the static theme: fonts, cursor, icons,
  shape (gaps, rounding, opacity) and a fallback palette;
- **colours that follow the wallpaper**: every time the wallpaper script
  switches the wallpaper, the palette is regenerated and spread to every
  themed program, live where the program allows it.

## Goals

- Changing the wallpaper (`util_scripts/hyprpaper_iterator.sh`, including
  the `--current` call at login) re-themes kitty, Hyprland borders, swaync,
  hyprlock, Firefox, GTK/Qt apps and the qsbar bar.
- Live (no restart) for kitty, Hyprland, swaync, Firefox chrome (via
  Pywalfox) and the bar. Next launch is acceptable for hyprlock, GTK/Qt apps
  and Firefox about: pages.
- A fresh install, before any wallpaper has been applied, looks like today
  (Catppuccin Mocha), rendered through the same templates.
- Fonts, cursor, icons and shape tokens are edited in one module and read by
  every consumer.
- Works for all three users (`xilch`, `zilch`, `regnm0ln1`) on all hosts,
  since all of them import the same home-modules.

## Non-goals

- Stylix. It was considered and dropped; see Approaches.
- Light mode. Dark only (`matugen -m dark`).
- Changing the qsbar repo itself. That is the user's own follow-up work; this
  design only defines the file the bar reads (see "Bar contract").
- Theming apps that are not themed today (btop, VS Code, Spotify, …).
- Theming the boot or TTY console.

## Anti-goals

- A `nixos-rebuild` being needed to follow a wallpaper change.
- Activation or a wallpaper switch failing or hanging because some program
  isn't running (e.g. Firefox closed, swaync not started). Reload steps must
  be best-effort.
- Unreadable terminal output: kitty's red/green/yellow must still read as
  red/green/yellow whatever the wallpaper.
- Losing the Firefox structure work: vertical tabs, the 36px collapsed
  strip, the pinned new-tab button, hidden launcher buttons and scrollbar.

## Approaches

| | Approach | Trade-off |
|---|---|---|
| A | Stylix only, fixed Catppuccin | Simple and fully pure, but colours can't follow the wallpaper without a rebuild. |
| B | Stylix plus matugen | Stylix brings fonts, GTK/Qt and boot theming, but its colour targets clash with matugen's and would each have to be switched off. |
| **C** | **matugen plus an own `theme.nix` module (chosen)** | Nothing fights over the same files. Gives up Stylix's ready-made GTK/Qt themes and its coverage of future apps. |

The user picked **C**. Fonts, cursor and icons are already set in
dedicated modules, so Stylix's remaining value didn't justify working
against it.

For Firefox, **Pywalfox** carries the colours (live, via the theme API) and
`userChrome.css` keeps only structure. Pywalfox's mapping can't be set from
Nix: it keeps its settings in `browser.storage.local` and doesn't read managed
storage. The user chose to **control the mapping by the order colours are
written into its input file**, rather than patching Pywalfox or writing an own
theme extension.

## Design

### 1. `home-modules/theme.nix`: the single source

A home-manager module declaring `options.theme.*`, with values set in the same
file (one place to edit). Imported by every `users/*.nix`, or by each module
that reads it.

- `theme.fonts.{sans, serif, mono, emoji}` (name plus package) and
  `theme.fonts.size`. Values come from today's `home-modules/fonts.nix`
  (Inter, Source Serif Pro, Iosevka Nerd Font). `fonts.nix` reads these
  instead of literals.
- `theme.cursor` (package, name, size), moved from `cursor.nix`.
- `theme.icons` (package, name), moved from `icons.nix`.
- `theme.shape`: `gapsIn = 10`, `gapsOut = { top = 6; right = 30; bottom = 30;
  left = 30; }`, `rounding = 3`, `borderSize = 2`, `opacity` (kitty
  background 0.8, bar 0.92). Read by `hyprland.nix`, swaync (margins) and the
  bar JSON.
- `theme.matugen.{scheme, contrast}`: defaults `scheme-tonal-spot` and `0`.
- `theme.fallbackPalette`: Catppuccin Mocha expressed as a full matugen
  palette JSON (see 3).
- `theme.dir`: the runtime output directory,
  `${config.xdg.cacheHome}/theme`.
- `theme.wallpaperDir`: default `${config.home.homeDirectory}/images/backgrounds`,
  each user's own folder (it exists for every user today). The packaged
  wallpaper script reads it instead of the hardcoded `$HOME/images/backgrounds`.
  An empty or missing folder exits cleanly and leaves the current palette.

Consumers that change: `kitty.nix` (font becomes `theme.fonts.mono`, replacing
`adwaita-sans`, which the user accepted), `fonts.nix`, `cursor.nix`,
`icons.nix`, `hyprland.nix`, `hyprlock.nix`, `swaync.nix`, `firefox.nix`, and
`qsbar.nix` (passes the font and shape into the bar JSON).

### 2. matugen config and templates

- The matugen config is generated by Nix:
  `xdg.configFile."matugen/config.toml"`.
- The templates live in the repo under `home-modules/theme/templates/`.
- Every template renders into `theme.dir`, which is outside the Nix store and
  written by matugen. Each template's `post_hook` reloads its program and ends
  in `|| true`.
- `[config.custom_colors]` holds the 14 Catppuccin Mocha accents (rosewater …
  lavender) with `harmonize`. They get shifted toward the wallpaper's source
  colour but keep their hue identity. They supply kitty's ANSI colours and
  the bar's named accents.

Verified with matugen 4.2 here:
- Template syntax is `{{colors.<role>.default.hex}}` and `.hex_stripped`.
- `custom_colors` become `colors.<name>`.
- `post_hook` runs after rendering.
- `matugen json <file>` renders the same templates from a supplied palette.
  In this mode custom colours are not generated, so the fallback palette must
  contain them.

| Template output (in `theme.dir`) | Consumer | Reload (`post_hook`) |
|---|---|---|
| `kitty.conf` (fg/bg, cursor, selection, borders, tabs, color0–15) | `programs.kitty.extraConfig = "include ${theme.dir}/kitty.conf"`, placed after `settings` so it wins | `pkill -USR1 -x kitty` |
| `hyprland.lua` returning `{ active_border = "...", inactive_border = "..." }` | `hyprland.nix` loads it with `pcall(dofile, …)` and uses the result for `general.col.*`, falling back to Nix-side colours if missing | `hyprctl reload` |
| `hyprlock.conf` defining `$primary`, `$surface`, `$on_surface`, `$error`… | `programs.hyprlock.settings.source`; the settings use the variables | none (read on every lock) |
| `swaync.css` (the `@define-color` block now at the top of `swaync/style.css`) | `swaync.nix` style `@import`s it; the rest of `style.css` keeps the structure | `swaync-client -rs` |
| `gtk.css` (adw-gtk3 / libadwaita `@define-color` set) | symlinked into `gtk-3.0/` and `gtk-4.0/` (see 4) | none (next launch) |
| `qt6ct-colors.conf` | `qt6ctSettings.Appearance.{custom_palette = true; color_scheme_path}` | none (next launch) |
| `firefox.css` (`--ctp-*` style tokens for about: pages) | `userContent.css` imports it (see 5) | none (next Firefox start) |
| `wal/colors.json` (Pywalfox input, see 5) | written to `${xdg.cacheHome}/wal/colors.json` | `pywalfox update` |
| `qsbar.json` (see "Bar contract") | the bar watches it | none (the bar watches the file) |

The kitty ANSI colours use the harmonized accents: 1/9 red, 2/10 green,
3/11 yellow, 4/12 blue, 5/13 pink, 6/14 teal. Color0/8/7/15 come from surface
and on-surface roles. This was the user's call: readable colours over raw
wallpaper colours.

### 3. Entry point and fallback

- **`theme-apply`**: a `writeShellApplication` on `home.packages`.
  - `theme-apply <image>` runs
    `matugen image <image> -m dark -t <scheme> --contrast <c> --source-color-index 0 -c <config>`.
  - `--source-color-index 0` is required: without it matugen prompts
    interactively when an image has several candidate colours.
  - It records the image path in `theme.dir/wallpaper`, which Pywalfox's
    input needs.
- **Wallpaper script** (*my call:* packaged with `writeShellApplication` from
  `hyprland.nix` instead of run from the repo path, so the primary monitor can
  be substituted from Nix): it calls `theme-apply "$FILE"`
  after setting the wallpaper. It does this only for the primary monitor
  (`host.wallpaperMonitor`), so on nixpix the secondary monitor's wallpaper
  never drives the theme. That is my call: one palette, from the main screen.
- **Fallback**: Nix writes `theme.fallbackPalette` as JSON in matugen's
  palette shape, with every role the templates use plus the 14 custom accent
  names, set to Catppuccin Mocha. A `home.activation` step (after
  `writeBoundary`) runs `matugen json <fallback> -c <config>` **only if
  `theme.dir/kitty.conf` does not exist**. A fresh install or a cleared cache
  therefore gets Mocha through the real templates, and a later rebuild never
  overwrites the wallpaper palette. Errors in this step are logged but must not
  fail activation.
- *Intended:* since every login runs the script with `--current`, the Mocha
  fallback is only seen until the first Hyprland session; from then on the
  palette always comes from a wallpaper. The fallback is a safety net.
- The current hand-tuned Mocha mapping (e.g. kitty's `#06213b` tab colours,
  Hyprland's `#780fad` border) is replaced by the template mapping. The
  fallback reproduces Mocha's palette, not every one-off tweak.

### 4. GTK and Qt

- **GTK**: `gtk.theme` is `adw-gtk3-dark` (package `adw-gtk3`).
  `gtk-3.0/gtk.css` and `gtk-4.0/gtk.css` are
  `config.lib.file.mkOutOfStoreSymlink "${theme.dir}/gtk.css"`, so
  home-manager owns the link and matugen owns the content. Also set
  `dconf` `org.gnome.desktop.interface.color-scheme = "prefer-dark"`, which
  replaces the "nothing asks for dark mode" workaround noted in
  `firefox.nix`.
- **Qt**: `icons.nix` currently sets `style = "kvantum"` with no Kvantum
  theme. This switches to qt6ct's `Fusion` style with the matugen colour
  scheme, which gives one fewer moving part. That is my call.

### 5. Firefox: Pywalfox for colours, CSS for structure

- **Install**: in `firefox.nix`, the policy `ExtensionSettings` force-installs
  `pywalfox@frewacom.org` (AMO slug `pywalfox`) like uBlock/Bitwarden, and
  `programs.firefox.nativeMessagingHosts = [ pkgs.pywalfox-native ]`.
  pywalfox-native 2.9.0 is in nixpkgs. The builder must confirm the add-on ID
  from AMO.
- **What Pywalfox reads**, from pywalfox-native `config.py`/`fetcher.py`:
  - the file is `$XDG_CACHE_HOME/wal/colors.json`;
  - it needs a top-level `colors` object with at least 16 entries, taken in
    **JSON key order** (not by name);
  - it needs a top-level `wallpaper` string, otherwise it errors.
- **How Pywalfox maps the slots** (extension `default-themes.ts`,
  `generators.ts`; dark template):
  - `background` = slot 0. Frame, top separator, new-tab background, highlight
    text.
  - `backgroundLight` = slot 0 brightened (each channel × 2.25). Toolbar,
    selected tab, tab line, sidebar, popups, separators, new-tab cards.
  - `backgroundExtra` = slot 0 brightened (× 2.85). URL field, button hover and
    active.
  - `accentPrimary` = **slot 10**. Icons, loading indicator, field, popup and
    sidebar highlight.
  - `accentSecondary` = **slot 13**. Attention icons.
  - `text` = **slot 15**. Tab, field, popup, sidebar text.
  - `textFocus` = always `#ffffff`. Selected tab text, toolbar text, focused
    field text.
- **So the template `wal/colors.json` writes** (keys `color0`…`color15`, in
  order):
  - `color0` = `surface_container_lowest`. It must be dark, because Pywalfox
    brightens it multiplicatively for toolbar and field.
  - `color10` = `primary`.
  - `color13` = `tertiary`.
  - `color15` = `on_surface`.
  - The other slots repeat the kitty ANSI colours for completeness; they are
    unused by Firefox.
  - `wallpaper` = the path recorded by `theme-apply`.
- **Known limit**: toolbar and selected-tab text is always white. Accepted for
  now; the user said they'll ask for changes after seeing it.
- **`userChrome.css`**:
  - Delete the colour block (the `:root` `--toolbox-*`, `--toolbar-*`,
    `--sidebar-*`, `--tab-*-color*` overrides) so Pywalfox's theme shows
    through.
  - Keep every structural rule.
  - The two remaining colour uses (the new-tab divider and the selected tab
    label) switch to theme-provided variables (`--lwt-*` /
    `--toolbarbutton-icon-fill`, or whatever Firefox exposes from the active
    theme). Verify the names in the Browser Toolbox.
  - `mocha.css` is no longer read by `userChrome`.
- **`userContent.css`**: keeps its structure rules. Its colour tokens come from
  `${theme.dir}/firefox.css`, which replaces `mocha.css`. It reaches the
  profile through a `mkOutOfStoreSymlink` at
  `<profile>/chrome/theme.css`, and userContent starts with
  `@import "theme.css";`. The `@-moz-document` wrapper stays.
  Delete `firefox/mocha.css`.

### Bar contract (`theme.dir/qsbar.json`)

The user is changing qsbar to read this file and live-reload it, e.g. with
Quickshell's `FileView` with `watchChanges`. The path is passed through a new
env var or an HM option. The exact plumbing is the bar's business.

Keys reuse `Theme.qml`'s existing property names, so the bar change is
"override these properties from JSON":

```json
{
  "colors": {
    "crust": "#…", "mantle": "#…", "base": "#…",
    "surface0": "#…", "surface1": "#…", "surface2": "#…", "overlay0": "#…",
    "text": "#…", "subtext1": "#…", "subtext0": "#…",
    "rosewater": "#…", "flamingo": "#…", "pink": "#…", "mauve": "#…",
    "red": "#…", "maroon": "#…", "peach": "#…", "yellow": "#…",
    "green": "#…", "teal": "#…", "sky": "#…", "sapphire": "#…",
    "blue": "#…", "lavender": "#…"
  }
}
```

Proposed role mapping. The template is the single place to tune it.

| Bar key | matugen role |
|---|---|
| crust | `surface_container_lowest` |
| mantle | `surface_container_low` |
| base | `surface` |
| surface0 | `surface_container` |
| surface1 | `surface_container_high` |
| surface2 | `surface_container_highest` |
| overlay0 | `outline` |
| text | `on_surface` |
| subtext1 | `on_surface_variant` |
| subtext0 | `outline` |
| mauve | `primary` (the main accent) |
| lavender | `secondary` |
| other accents | the harmonized custom colours of the same name |

Static (non-colour) values come from Nix, not matugen:
- `theme.fonts.mono` → `font`;
- `theme.shape` gapsOut top / left / right and rounding → `barMargin`,
  `barMarginH`, `barRadius`;
- the bar opacity → `barOpacity`.

*My call:* these go in a `theme` key of the same `qsbar.json`, baked into the
matugen template by Nix. The bar's own HM runtime config only carries
`bar`/`dashboard`/`plugins` and adding keys there would mean changing qsbar.

Until the user's qsbar change lands, `qsbar.json` is written but unread: the
bar keeps its hardcoded Mocha. That is expected, not a failure of this work.

## Constraints

- matugen 4.2.0 and pywalfox-native 2.9.0 from nixpkgs-unstable (as locked).
- The Hyprland config uses home-manager's Lua `configType`. Loading the
  generated Lua needs raw Lua in the config, through `mkLuaInline` or an
  extra-config option; the builder checks which the module offers.
- The Firefox profile is `profiles.zilch` for every user. The chrome path is
  wherever home-manager puts that profile; check `programs.firefox.configPath`
  on the locked HM.
- The SSH-fetched inputs (qsbar, depot) can't be fetched from inside the
  Claude sandbox. Builds and evals that need them run outside it.

## Left to the builder

- Exact template contents beyond the mappings above, and the role mapping
  for swaync, hyprlock and GTK, following the bar mapping's spirit.
- The firefox theme-variable names for the two leftover colour rules.
- Whether `theme.nix` is imported per module or per user file.
