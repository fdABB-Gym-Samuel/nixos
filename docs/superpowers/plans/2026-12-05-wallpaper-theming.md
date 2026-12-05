# Wallpaper-driven theming Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One home-manager `theme` module for static theming, plus matugen
regenerating colours from the wallpaper and pushing them to kitty, Hyprland,
hyprlock, swaync, GTK/Qt, Firefox (Pywalfox) and the qsbar colours file.

**Architecture:** `home-modules/theme.nix` declares `options.theme.*` and a
registry `theme.templates.<name>`. Each consumer module registers its own
matugen template there. The theme module turns the registry into
`~/.config/matugen/config.toml`, a Catppuccin Mocha fallback palette JSON, a
`theme-apply` command and an activation step. Templates render into
`~/.cache/theme/` (outside the store); consumers include/import/symlink
those files.

**Tech Stack:** Nix flakes, home-manager (Hyprland Lua `configType`),
matugen 4.2.0, pywalfox-native 2.9.0, Hyprland, kitty, swaync, hyprlock,
Firefox.

**Spec:** `docs/superpowers/specs/2026-11-30-wallpaper-theming-design.md`

## Global Constraints

- Dark only: always `matugen … -m dark`.
- Default scheme `scheme-tonal-spot`, contrast `0`.
- Always pass `--source-color-index 0` to `matugen image`. Without it matugen
  blocks on an interactive prompt.
- Every matugen `post_hook` ends in `|| true`, and the activation step never
  fails activation.
- Runtime output dir is `theme.dir = "${config.xdg.cacheHome}/theme"`. The
  Pywalfox input is `${config.xdg.cacheHome}/wal/colors.json`.
- The fallback palette is Catppuccin Mocha. It is applied only when
  `${theme.dir}/kitty.conf` does not exist.
- Templates live in `home-modules/theme/templates/`.
- Every user (`xilch`, `zilch`, `regnm0ln1`) imports the same modules. Never
  hardcode a username or home path. The Firefox profile is
  `programs.firefox.profiles.zilch` for all users.
- `theme.wallpaperDir` defaults to `${config.home.homeDirectory}/images/backgrounds`.
- Only the host's primary monitor (`host.wallpaperMonitor` in `hyprland.nix`)
  drives `theme-apply`.
- Don't modify the qsbar repo.
- Format with `nix fmt` before every commit. The flake's `checks.formatting`
  enforces it.

**Verification environment:** the `quickshell-bar` and `depot` inputs are
fetched over SSH, which fails inside the Claude sandbox. Run any command that
evaluates `nixosConfigurations` (all `nix eval .#nixosConfigurations…`,
`nix build`, `nix flake check`) with `dangerouslyDisableSandbox: true`, or ask
the user to run it with `! <command>`. Shorthand used below:

```
HM=.#nixosConfigurations.kunlun.config.home-manager.users.xilch
```

## Review Focus

1. **A wallpaper switch while a program is down** (Firefox closed, swaync not
   running, no kitty open): every hook must exit 0 and `theme-apply` must
   still finish. Test in Task 2: `theme-apply` with a hook that runs `false`
   returns 0.
2. **A rebuild after a wallpaper was applied** must not reset the colours to
   Mocha. Test in Task 2: the activation guard skips when `kitty.conf`
   exists.
3. **A wallpaper path with spaces or quotes:** `theme-apply` and the
   wallpaper script must quote it. Test in Task 4: run `theme-apply` on
   `"$TMP/my wall'paper.png"`.
4. **An empty or missing `wallpaperDir`:** the wallpaper script exits 0 and
   leaves the palette alone. Test in Task 4.
5. **kitty's ANSI colours under a monochrome wallpaper:** red, green and
   yellow must stay distinguishable. Test in Task 3: render from
   `matugen color hex "#808080"` and assert `color1` ≠ `color2` ≠ `color3`,
   with color1's hue in the red range (hue < 30° or > 330°).

---

### Task 1: `theme.nix`: static tokens and migrating fonts, cursor and icons

**Files:**
- Create: `home-modules/theme.nix`
- Modify: `home-modules/fonts.nix`, `home-modules/cursor.nix`,
  `home-modules/icons.nix`, `users/xilch.nix`, `users/zilch.nix`,
  `users/regnm0ln1.nix` (add `../home-modules/theme.nix` to `imports`)

**Interfaces:**
- Produces, as options under `theme`, each with a default equal to today's
  values:
  - `fonts.{sans,serif,mono,emoji}`: `{ name: str; package: package; }`.
    Defaults: `Inter`/`pkgs.inter`, `Source Serif Pro`/`pkgs.source-serif-pro`,
    `Iosevka Nerd Font`/`pkgs.nerd-fonts.iosevka`,
    `Noto Color Emoji`/`pkgs.noto-fonts-color-emoji`.
  - `fonts.size`: int, default `11`.
  - `cursor`: `{ package; name; size; }`. Default
    `pkgs.bibata-cursors`, `"Bibata-Modern-Classic"`, `16`.
  - `icons`: `{ package; name; }`. Default `pkgs.papirus-icon-theme`,
    `"Papirus-Dark"`.
  - `shape.gapsIn` (default 10), `shape.gapsOut` (`{top=6; right=30;
    bottom=30; left=30;}`), `shape.rounding` (3), `shape.borderSize` (2),
    `shape.opacity.terminal` (0.8), `shape.opacity.bar` (0.92).
  - `matugen.scheme` (default `"scheme-tonal-spot"`), `matugen.contrast`
    (float, default `0.0`).
  - `dir` (str, default `"${config.xdg.cacheHome}/theme"`).
  - `wallpaperDir` (str, default
    `"${config.home.homeDirectory}/images/backgrounds"`).
- Task 2 adds more options to this same file.

- [ ] **Step 1: Write the failing check.** Run
  `nix eval --json $HM.theme.fonts.mono.name`.
  Expected: an error, `attribute 'theme' missing`.
- [ ] **Step 2: Create `theme.nix`** with the options above, and add it to
  the three users' `imports`.
- [ ] **Step 3: Migrate the three modules.**
  - `fonts.nix`: `defaultFonts.{serif,sansSerif,monospace,emoji}` use
    `[ config.theme.fonts.<x>.name ]`. Keep `"Liberation Serif"` as the
    second serif.
  - `cursor.nix`: use `theme.cursor.*`.
  - `icons.nix`: the GTK `iconTheme` and qt6ct `icon_theme` use
    `theme.icons.*`. Task 6 changes the Qt style.
- [ ] **Step 4: Verify.** Each of these must print the old literal:
  - `nix eval --raw $HM.theme.fonts.mono.name` → `Iosevka Nerd Font`
  - `nix eval --json $HM.fonts.fontconfig.defaultFonts.monospace` →
    `["Iosevka Nerd Font"]`
  - `nix eval --raw $HM.home.pointerCursor.name` → `Bibata-Modern-Classic`
  - `nix eval --raw $HM.gtk.iconTheme.name` → `Papirus-Dark`. Today's value
    is `Papirus`; the change is deliberate, so the GTK and Qt icon names
    match.
- [ ] **Step 5: Commit**: `nix fmt`, then
  `git add home-modules users && git commit -m "Add theme module for fonts, cursor, icons and shape"`.

### Task 2: matugen engine: template registry, fallback, `theme-apply`, activation

**Files:**
- Modify: `home-modules/theme.nix`
- Create: `home-modules/theme/fallback.nix`, which returns the Mocha role
  attrset
- Create: `home-modules/theme/templates/test.txt`, used only by the check
- Modify: `flake.nix`, adding `checks.${system}.theme`

**Interfaces:**
- Produces the option
  `theme.templates = attrsOf (submodule { input: path; output: str; postHook: nullOr str (default null); })`.
  `output` is absolute; consumers use `"${config.theme.dir}/<file>"`.
- Produces read-only options:
  - `theme.build.config`: path. The `config.toml` store file.
  - `theme.build.fallbackJson`: path.
  - `theme.build.apply`: package. A `writeShellApplication` named
    `theme-apply`, with `matugen` on its PATH. It's added to `home.packages`.
  - `theme.build.check`: derivation. It renders every registered template
    from the fallback into `$out` and fails if matugen fails.
- `config.toml` shape:
  - `[config.custom_colors]` holds the 14 Mocha accents (rosewater `#f5e0dc`,
    flamingo `#f2cdcd`, pink `#f5c2e7`, mauve `#cba6f7`, red `#f38ba8`,
    maroon `#eba0ac`, peach `#fab387`, yellow `#f9e2af`, green `#a6e3a1`,
    teal `#94e2d5`, sky `#89dceb`, sapphire `#74c7ec`, blue `#89b4fa`,
    lavender `#b4befe`), each as `{ color = "…"; blend = true; }`. Check the
    harmonize key against matugen 4.2 (`harmonize`/`blend` both appear in the
    binary). The output must be harmonized; the design's verified test turned
    `#f38ba8` into `#fbb0d8` with a mauve source.
  - One `[templates.<name>]` per registry entry, with
    `input_path`/`output_path`/`post_hook`. `post_hook` gets ` || true`
    appended when non-null.
- Fallback JSON shape: `{ "colors": { <role>: { "dark": {"color": hex}, "default": {"color": hex}, "light": {"color": hex} } }, "mode": "dark", "is_dark_mode": true }`.
  All three variants use the same hex. Roles and their hex values:

  | role(s) | hex |
  |---|---|
  | surface_container_lowest | `#11111b` |
  | surface_container_low, surface_dim | `#181825` |
  | surface, background | `#1e1e2e` |
  | surface_container | `#313244` |
  | surface_container_high, outline_variant, surface_variant | `#45475a` |
  | surface_container_highest, surface_bright | `#585b70` |
  | outline | `#6c7086` |
  | on_surface, on_background | `#cdd6f4` |
  | on_surface_variant | `#bac2de` |
  | primary, source_color | `#cba6f7` |
  | secondary | `#b4befe` |
  | tertiary | `#f5c2e7` |
  | error | `#f38ba8` |
  | on_primary, on_secondary, on_tertiary, on_error | `#11111b` |
  | the 14 accent names | the values listed above |

  Add more roles here if a later task's template uses one; the check fails
  on any missing role.
- `theme-apply <image>`:
  1. Fails with usage text if the argument is missing or the file doesn't
     exist.
  2. Runs `mkdir -p "$dir"` and writes the absolute image path to
     `"$dir/wallpaper"`.
  3. Runs `matugen image "$1" -m dark -t <scheme> --contrast <c> --source-color-index 0 -c <config> -q`.
- Activation is
  `home.activation.themeFallback = lib.hm.dag.entryAfter ["writeBoundary"] …`.
  - It does nothing if `${theme.dir}/kitty.conf` exists.
  - Otherwise it runs `matugen json <fallbackJson> -c <config> -q || echo "theme: fallback render failed" >&2`.
  - Until Task 3 registers kitty, the guard file can't exist yet. That's
    fine.

- [ ] **Step 1: Write the failing check.** In `flake.nix`, set
  `checks.${system}.theme = self.nixosConfigurations.kunlun.config.home-manager.users.xilch.theme.build.check;`.
  `build.check` renders every registered template, plus one template that
  exists only inside the check (`test.txt`, containing
  `{{colors.surface.default.hex}} {{colors.red.default.hex}}`), so real users
  never get it. It asserts that `$out/theme/test.txt` equals
  `#1e1e2e #f38ba8`.
  Run: `nix build .#checks.x86_64-linux.theme`.
  Expected: FAIL, `theme.build` doesn't exist.
- [ ] **Step 2: Implement** the registry, `fallback.nix`, `build.config`,
  `build.fallbackJson`, `build.apply`, `build.check` (with the output-path rewrite above) and the activation
  step. In the check, set `HOME=$TMPDIR`. Hooks run inside the check, so the
  `|| true` keeps them harmless.
- [ ] **Step 3: Run the check.** `nix build .#checks.x86_64-linux.theme`
  must pass.
- [ ] **Step 4: Write and run the hook-failure test (Review Focus 1).** In
  the check, also render with a temporary config whose `test` template has
  `post_hook = "false"`. Assert matugen exits 0 because of the appended
  `|| true`.
- [ ] **Step 5: Write and run the activation-guard test (Review Focus 2).**
  1. Extract the activation snippet into a script, `theme.build.fallbackScript`.
  2. Run it twice in the check against a temp `theme.dir`.
  3. Before the second run, write `MARKER` into `kitty.conf`, then assert
     it's still `MARKER`. Since kitty isn't registered yet, create
     `kitty.conf` manually in the test.
- [ ] **Step 6: Commit**: `nix fmt`, then
  `git add -A home-modules flake.nix && git commit -m "Add matugen template engine with Mocha fallback"`.

### Task 3: kitty

**Files:**
- Create: `home-modules/theme/templates/kitty.conf`
- Modify: `home-modules/kitty.nix`

**Interfaces:**
- Consumes: `theme.templates`, `theme.dir`, `theme.fonts.mono`,
  `theme.shape.opacity.terminal` (Tasks 1 and 2).
- Produces: `${theme.dir}/kitty.conf`, the activation guard file.

- [ ] **Step 1: Write the failing test.** Extend the `theme` check so that
  `$out/theme/kitty.conf` contains the lines `background #1e1e2e`,
  `foreground #cdd6f4` and `color1 #f38ba8`.
  Add a second render from `matugen color hex "#808080"` and assert (Review
  Focus 5):
  - `color1`, `color2` and `color3` are pairwise different;
  - `color1`'s hue is < 30 or > 330. Compute it with a small awk/jq HSL
    conversion in the check.

  Run the check. Expected: FAIL, no `kitty.conf`.
- [ ] **Step 2: Write the template and register it.**
  - The template sets foreground/background (on_surface/surface), cursor and
    selection (primary), `active_border_color` (primary),
    `inactive_border_color` (outline), tab colours (surface_container /
    primary), `color0` = surface_container_high, `color8` = outline,
    `color7` = on_surface_variant, `color15` = on_surface, and 1/9 red,
    2/10 green, 3/11 yellow, 4/12 blue, 5/13 pink, 6/14 teal from the
    harmonized accents.
  - Register it with `postHook = "pkill -USR1 -x kitty"`.
  - In `kitty.nix`:
    - delete every colour key and the `#06213b` tab colours;
    - keep `tab_bar_*`, `tab_separator`, `background_opacity`
      (= `theme.shape.opacity.terminal`), `background_blur` and the
      font-style keys;
    - set `font_family = theme.fonts.mono.name`;
    - set `programs.kitty.extraConfig = lib.mkAfter "include ${config.theme.dir}/kitty.conf"`.
      HM emits `settings` at mkOrder 540, so mkAfter puts the include last.
- [ ] **Step 3: Run the check.** It must pass. Then
  `nix eval --raw $HM.xdg.configFile."kitty/kitty.conf".text | tail -1`
  must print the `include` line.
- [ ] **Step 4: Commit**: `nix fmt`, then
  `git commit -am "Theme kitty from matugen"` (also `git add` the template).

### Task 4: Hyprland borders, packaged wallpaper script, shape tokens

**Files:**
- Create: `home-modules/theme/templates/hyprland.lua`
- Create: `home-modules/theme/wallpaper.nix`, which returns a
  `writeShellApplication`
- Modify: `home-modules/hyprland.nix`
- Delete: `util_scripts/hyprpaper_iterator.sh` (its logic moves to
  `wallpaper.nix`)

**Interfaces:**
- Consumes: `theme.build.apply`, `theme.wallpaperDir`, `theme.shape.*`.
- Produces: the package `theme-wallpaper`, with usage
  `theme-wallpaper <monitor> [--current] [--primary]`. It does exactly what
  `hyprpaper_iterator.sh` does today (state in `~/.cache/hyprpaper`), with
  two changes:
  - `WALLPAPER_DIR` is substituted from `theme.wallpaperDir`;
  - after setting the wallpaper, it runs `theme-apply "$FILE"` only when
    `--primary` is given.
- `hyprland.nix`:
  - `wallpaperScript` becomes `lib.getExe theme-wallpaper`;
  - startup and keybind calls on `host.wallpaperMonitor` pass `--primary`;
  - calls on `wallpaperMonitorSecondary` don't.
- Generated Lua: `${theme.dir}/hyprland.lua` returns
  `{ active_border = "rgba(<primary stripped>ff)", inactive_border = "rgba(<outline_variant stripped>55)" }`.
  `hyprland.nix` appends this to `wayland.windowManager.hyprland.extraConfig`
  (appended after the generated `hl.config(...)` call):

  ```lua
  local ok, c = pcall(dofile, "<theme.dir>/hyprland.lua")
  if ok and type(c) == "table" then
    hl.config({ general = { col = c } })
  end
  ```

  Keep the Nix-side `general.col` values as the fallback.
- Shape: `gaps_in`, `gaps_out`, `border_size` and `rounding` come from
  `theme.shape`.

- [ ] **Step 1: Write the failing test.** Extend the `theme` check:
  `$out/theme/hyprland.lua` contains `rgba(cba6f7ff)`, and
  `lua -e 'local c = dofile("'$out'/theme/hyprland.lua"); assert(c.active_border)'`
  passes (add `pkgs.lua` to the check inputs).
  Run it. Expected: FAIL.
- [ ] **Step 2: Write the wallpaper tests.** Add a second derivation,
  `checks.${system}.theme-wallpaper`, that runs `theme-wallpaper` with
  `hyprctl`, `hyprpaper` and `theme-apply` stubbed on PATH as scripts that
  log their arguments. It asserts:
  - (Review Focus 4) with an empty `wallpaperDir`, `theme-wallpaper eDP-1 --primary`
    exits 0 and the `theme-apply` stub was not called;
  - (Review Focus 3) with one file named `my wall'paper.png`, the stub
    receives exactly that path as a single argument;
  - without `--primary`, `theme-apply` isn't called.

  Run it. Expected: FAIL.
- [ ] **Step 3: Implement** the template and its registration
  (`postHook = "hyprctl reload"`), `wallpaper.nix`, the `hyprland.nix`
  changes, and delete the old script.
- [ ] **Step 4: Run both checks** (`theme` and `theme-wallpaper`). Both must
  pass. Then `nix eval --raw $HM.xdg.configFile."hypr/hyprland.lua".text | grep -c 'pcall(dofile'`
  must print `1`.
- [ ] **Step 5: Commit**: `nix fmt`, then
  `git add -A && git commit -m "Theme Hyprland borders and package wallpaper script"`.

### Task 5: hyprlock and swaync

**Files:**
- Create: `home-modules/theme/templates/hyprlock.conf`,
  `home-modules/theme/templates/swaync.css`
- Modify: `home-modules/hyprlock.nix`, `home-modules/swaync.nix`,
  `home-modules/swaync/style.css`

**Interfaces:**
- Consumes: `theme.templates`, `theme.dir`, `theme.fonts`, `theme.shape`.
- hyprlock template: defines `$surface`, `$on_surface`, `$primary`,
  `$outline` and `$error` as hyprlang `rgb(<hex_stripped>)` values. Wire it
  in with `programs.hyprlock.settings.source = "${theme.dir}/hyprlock.conf"`.
  hyprlock's colour settings use the variables, keeping the current alpha
  suffixes as `rgba(<hex_stripped>ee)` where they have one. That means
  defining extra `$surface_a` / `$on_surface_a` variables in the template
  with `ee` alpha. `font_family` comes from `theme.fonts.mono.name`. No hook.
- swaync template: the `@define-color` block now at the top of
  `swaync/style.css`, with the same 13 names (base, mantle, crust,
  surface0–2, overlay0, subtext0, text, mauve, lavender, red), mapped with
  the same roles as the bar table in the spec (Task 7). Also
  `--noti-bg: r, g, b` from surface; check that matugen 4.2 exposes the rgb
  components (`.rgb` / `{{colors.surface.default.red}}`).
  - `swaync.nix` style becomes the default-sheet `@import`, then
    `@import url("file://${theme.dir}/swaync.css");`, then the rest of
    `style.css`.
  - Delete the `@define-color` block and the `--noti-bg` line from
    `style.css`.
  - The font-family line uses `theme.fonts.sans.name`. Make `style.css` a
    Nix string with interpolation, or replace a placeholder with
    `builtins.replaceStrings`.
  - Hook: `swaync-client -rs`.
  - Margins come from `theme.shape.gapsOut`.

- [ ] **Step 1: Write the failing test.** In the `theme` check:
  `$out/theme/hyprlock.conf` contains `$primary = rgb(cba6f7)`, and
  `$out/theme/swaync.css` contains `@define-color base #1e1e2e;`.
  Run it. Expected: FAIL.
- [ ] **Step 2: Implement** both templates, the registrations and the
  module edits.
- [ ] **Step 3: Verify.**
  - The `theme` check passes.
  - `nix eval --json $HM.programs.hyprlock.settings.source` prints the
    theme path.
  - `nix eval --raw $HM.services.swaync.style | grep -c 'theme/swaync.css'`
    prints `1`.
- [ ] **Step 4: Commit**: `nix fmt`, then
  `git add -A && git commit -m "Theme hyprlock and swaync from matugen"`.

### Task 6: GTK and Qt

**Files:**
- Create: `home-modules/theme/templates/gtk.css`,
  `home-modules/theme/templates/qt6ct-colors.conf`
- Modify: `home-modules/icons.nix`

**Interfaces:**
- GTK:
  - `gtk.theme = { name = "adw-gtk3-dark"; package = pkgs.adw-gtk3; }`.
  - `xdg.configFile."gtk-3.0/gtk.css".source` and `"gtk-4.0/gtk.css".source`
    are `config.lib.file.mkOutOfStoreSymlink "${theme.dir}/gtk.css"`.
  - `dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark"`.
  - The template defines the libadwaita named colours (`accent_color`,
    `accent_bg_color`, `accent_fg_color`, `window_bg_color`,
    `window_fg_color`, `view_bg_color`, `view_fg_color`, `headerbar_bg_color`,
    `headerbar_fg_color`, `card_bg_color`, `popover_bg_color`,
    `dialog_bg_color`, `sidebar_bg_color`) from the matching surface, primary
    and on-surface roles.
- Qt:
  - `qt.style` becomes `{ name = "Fusion"; }`, without the papirus package
    as style.
  - `qt6ctSettings.Appearance` is `{ style = "Fusion"; custom_palette = true; color_scheme_path = "${theme.dir}/qt6ct-colors.conf"; icon_theme = theme.icons.name; standard_dialogs = "xdgdesktopportal"; }`.
    This also fixes the existing `standar_dialogs` typo.
  - The qt6ct template follows qt6ct's `[ColorScheme] active_colors=…`
    format (21 `#ff`-prefixed ARGB values). Copy the role order from any
    file in `${pkgs.qt6Packages.qt6ct}/share/qt6ct/colors/`.
- Neither template has a hook.

- [ ] **Step 1: Write the failing test.** In the `theme` check:
  - `$out/theme/gtk.css` contains `@define-color window_bg_color #1e1e2e;`;
  - `$out/theme/qt6ct-colors.conf` has an `active_colors=` line with exactly 21
    comma-separated entries.

  Run it. Expected: FAIL.
- [ ] **Step 2: Implement** both templates and the `icons.nix` edits.
- [ ] **Step 3: Verify.**
  - The `theme` check passes.
  - `nix build $HM.home.activationPackage` succeeds. This catches a
    file-collision assertion if HM already manages `gtk-3.0/gtk.css`; if it
    does, set `gtk.gtk3.extraCss`/`gtk4.extraCss` to empty and point at the
    symlink only.
- [ ] **Step 4: Commit**: `nix fmt`, then
  `git add -A && git commit -m "Theme GTK and Qt from matugen"`.

### Task 7: Firefox (Pywalfox colours, CSS structure only) and the qsbar colours file

**Files:**
- Create: `home-modules/theme/templates/wal-colors.json`,
  `home-modules/theme/templates/firefox.css`,
  `home-modules/theme/templates/qsbar.json`
- Modify: `home-modules/firefox.nix`, `home-modules/firefox/userChrome.css`,
  `home-modules/firefox/userContent.css`, `home-modules/qsbar.nix`
- Delete: `home-modules/firefox/mocha.css`

**Interfaces:**
- **`wal-colors.json`** has output `${config.xdg.cacheHome}/wal/colors.json`
  and `postHook = "pywalfox update"`. Shape:
  `{"wallpaper": "<path>", "colors": {"color0": …, "color15": …}}`. Keys are
  written in order `color0`…`color15`.
  - `color0` = surface_container_lowest
  - `color10` = primary
  - `color13` = tertiary
  - `color15` = on_surface
  - The other slots copy kitty's ANSI mapping (Task 3).
  - `wallpaper`: matugen can't read files, so use the image path that matugen
    exposes in image mode (`{{image}}`). In the fallback, set `image` in the
    fallback JSON to `""`. Check that `{{image}}` renders in both modes, and
    add `"image": ""` to `fallback.nix` if needed.
- **Firefox:**
  - Add `pkgs.pywalfox-native` to `programs.firefox.nativeMessagingHosts`.
  - Force-install Pywalfox in `policies.ExtensionSettings` via
    `amo "pywalfox"`. Before writing the policy, look up its GUID at
    `https://addons.mozilla.org/api/v5/addons/addon/pywalfox/` (field
    `guid`).
  - Add `"pywalfox"`'s browser-action id to `unified-extensions-area` in
    `browser.uiCustomization.state`, following the Bitwarden entry.
- **`userChrome.css`:**
  - Delete the whole first `:root` colour block, except the 5 sizing vars
    (`--tab-min-height`, `--tab-collapsed-background-width`,
    `--tab-margin-inline-inner`, `--sidebar-expanded-launcher-width`, and the
    `sidebar-main` rule).
  - Replace `var(--ctp-surface0)` (new-tab divider) and `var(--ctp-text)`
    (selected tab label) with theme-API variables. First choice is
    `var(--sidebar-border-color)` and `var(--tab-selected-textcolor)`;
    confirm both in Browser Toolbox → Inspector on a running Firefox with
    Pywalfox applied, and report the names used.
  - Don't read `mocha.css` any more.
- **`userContent.css`:**
  - Starts with `@import "theme.css";`.
  - Its `--ctp-*` uses stay.
  - `firefox.nix` no longer concatenates `mocha.css`, but keeps the
    `@-moz-document` wrapper around the remaining rules (the `@import` must
    stay outside and first).
  - The `firefox.css` template defines the same 13 `--ctp-*` names as
    `mocha.css` today, under the same selector list
    (`:root, panel, menupopup, tooltip`), with the full token block moved
    from `mocha.css` (`--background-color-canvas` … `--button-text-color-destructive`).
  - Link it into the profile with
    `home.file."${config.programs.firefox.configPath}/${config.programs.firefox.profiles.zilch.path}/chrome/theme.css".source = config.lib.file.mkOutOfStoreSymlink "${theme.dir}/firefox.css"`.
    The HM path option is `configPath` (stateVersion 26.05 → legacy
    `.mozilla/firefox`). No hook.
- **qsbar:** `qsbar.json` has output `${theme.dir}/qsbar.json` and no hook.
  Its `colors` object uses exactly the 24 keys and roles of the spec's bar
  table. Its `theme` object is
  `{ "font": theme.fonts.mono.name, "barMargin": shape.gapsOut.top, "barMarginH": shape.gapsOut.left, "barRadius": shape.rounding, "barOpacity": shape.opacity.bar }`.
  Nix bakes those into the template text. Register the template from
  `qsbar.nix`.

- [ ] **Step 1: Write the failing test.** In the `theme` check:
  - `jq -r '.colors | keys_unsorted | join(",")' $out/wal/colors.json`
    equals `color0,color1,…,color15`, in order;
  - `.colors.color0 == "#11111b"`, `.colors.color10 == "#cba6f7"` and
    `.wallpaper` is a string;
  - `$out/theme/qsbar.json` is valid JSON with
    `.colors | keys | length == 24`, `.colors.mauve == "#cba6f7"` and
    `.theme.barRadius == 3`;
  - `$out/theme/firefox.css` contains `--ctp-base: #1e1e2e`.

  Run it. Expected: FAIL.
- [ ] **Step 2: Implement** the templates, registrations, `firefox.nix`
  edits, CSS edits, the `mocha.css` deletion and the `qsbar.nix`
  registration.
- [ ] **Step 3: Verify.**
  - The `theme` check passes.
  - `nix eval --raw '$HM.programs.firefox.profiles.zilch.userChrome' | grep -c ctp-`
    prints `0`.
  - `nix flake check` passes, including formatting.
- [ ] **Step 4: Commit**: `nix fmt`, then
  `git add -A && git commit -m "Theme Firefox via Pywalfox and write qsbar colours"`.

### Task 8: End-to-end on kunlun

The user runs this step, on the real session.

- [ ] **Step 1:** `sudo nixos-rebuild switch --flake .#kunlun`. On first
  activation, `~/.cache/theme/kitty.conf` should exist with
  `background #1e1e2e`.
- [ ] **Step 2:** Press `SHIFT+CTRL+ALT+Right`. kitty, Hyprland borders,
  swaync (open it with SUPER+N) and Firefox should all recolour without
  restarting, and `~/.cache/theme/qsbar.json` should change.
- [ ] **Step 3:** Lock with SUPER+L. hyprlock should use the new colours.
  Open a GTK app (nemo) and a Qt app. Both should use the new colours.
- [ ] **Step 4:** Run `sudo nixos-rebuild switch` again. The colours must
  stay on the wallpaper palette, not reset to Mocha (Review Focus 2).
- [ ] **Step 5:** Note anything that looks wrong, for the user to ask for
  changes ("ask for changes when I've seen how it looks").
