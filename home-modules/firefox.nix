{ config, pkgs, ... }:
let
  # Force-installed from AMO's "latest" URL; Firefox then keeps them updated.
  amo = slug: "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
in
{
  theme.build.extraChecks = ''
    # Pywalfox reads colours in key order: 0 = background, 10 = accent,
    # 13 = secondary accent, 15 = text.
    w=$out/wal/colors.json
    [ "$(jq -r '.colors | keys_unsorted | join(",")' $w)" = "$(seq -s, -f color%g 0 15)" ] \
      || fail "wal: colour keys out of order: $(jq -c '.colors | keys_unsorted' $w)"
    [ "$(jq -r .colors.color0 $w)" = "#11111b" ] || fail "wal: color0"
    [ "$(jq -r .colors.color10 $w)" = "#cba6f7" ] || fail "wal: color10"
    [ "$(jq -r .colors.color13 $w)" = "#f5c2e7" ] || fail "wal: color13"
    [ "$(jq -r .colors.color15 $w)" = "#cdd6f4" ] || fail "wal: color15"
    [ "$(jq -r '.wallpaper | type' $w)" = string ] || fail "wal: wallpaper is not a string"
    grep -qF -e '--ctp-base: #1e1e2e' $out/theme/firefox.css || fail "firefox.css base"
  '';

  programs.firefox = {
    enable = true;

    # Chrome tweaks Firefox has no prefs for, injected via autoconfig. Each is
    # opt-in per profile through a custom.* pref (see profiles below).
    # - disableMiddleClickClose: middle-click-closes-tab is hardcoded in
    #   tabbrowser/tabs.js, so swallow those clicks before they reach the strip.
    # - altArrowSwitchTabs: Alt+Left/Right go to the previous/next tab
    #   (wrapping) instead of Back/Forward, which stay on Ctrl+[ / Ctrl+].
    # - hideLauncherButtons: hide the "Customize sidebar" row under the
    #   vertical tabs. It lives in sidebar-main's shadow DOM, which
    #   userChrome.css can't reach, so inject a sheet into the shadow root.
    # - hideScrollbar: same for the tab list's scrollbar, which tabs.css sets
    #   via ::part() in a way userChrome.css can't override.
    package = pkgs.firefox.override {
      extraAutoConfig = ''
        pref("general.config.sandbox_enabled", false);
      '';
      extraPrefs = ''
        try {
          Services.obs.addObserver(win => {
            const enabled = name => Services.prefs.getBoolPref("custom." + name, false);
            if (enabled("tabs.disableMiddleClickClose")) {
              win.addEventListener("click", e => {
                if (e.button === 1 && e.target?.closest?.("tab")) e.stopPropagation();
              }, true);
            }
            if (enabled("tabs.altArrowSwitchTabs")) {
              win.addEventListener("keydown", e => {
                if (!e.altKey || e.ctrlKey || e.shiftKey || e.metaKey) return;
                const dir = { ArrowLeft: -1, ArrowRight: 1 }[e.key];
                if (!dir) return;
                e.preventDefault();
                e.stopPropagation();
                win.gBrowser.tabContainer.advanceSelectedTab(dir, true);
              }, true);
            }
            const adoptCss = (host, css) => {
              const sheet = new win.CSSStyleSheet();
              sheet.replaceSync(css);
              host.shadowRoot.adoptedStyleSheets = [...host.shadowRoot.adoptedStyleSheets, sheet];
            };
            if (enabled("sidebar.hideLauncherButtons")) {
              const main = win.document.querySelector("sidebar-main");
              win.customElements.whenDefined("sidebar-main")
                .then(() => main.updateComplete)
                .then(() => adoptCss(main, ".buttons-wrapper { display: none !important; }"));
            }
            if (enabled("tabs.hideScrollbar")) {
              adoptCss(win.gBrowser.tabContainer.arrowScrollbox, "scrollbox { scrollbar-width: none !important; }");
            }
          }, "browser-delayed-startup-finished");
        } catch (e) {
          Components.utils.reportError(e);
        }
      '';
    };

    # Pywalfox's helper, which reads ~/.cache/wal/colors.json.
    nativeMessagingHosts = [ pkgs.pywalfox-native ];

    policies = {
      ExtensionSettings = {
        "uBlock0@raymondhill.net" = {
          install_url = amo "ublock-origin";
          installation_mode = "force_installed";
          updates_disabled = false;
        };
        "{446900e4-71c2-419f-a6a7-df9c091e268b}" = {
          install_url = amo "bitwarden-password-manager";
          installation_mode = "force_installed";
          updates_disabled = false;
        };
        # Recolours the browser from the wallpaper (home-modules/theme).
        "pywalfox@frewacom.org" = {
          install_url = amo "pywalfox";
          installation_mode = "force_installed";
          updates_disabled = false;
        };
      };
      # Bitwarden replaces the built-in password manager.
      PasswordManagerEnabled = false;
      OfferToSaveLogins = false;

      # New tab / home page: just the search box, no ads or suggestions.
      # Firefox drops the whole policy if any key fails schema validation, so
      # check about:policies#errors after a Firefox update.
      FirefoxHome = {
        Search = true;
        TopSites = false;
        SponsoredTopSites = false;
        Highlights = false;
        Stories = false;
        SponsoredStories = false;
        Weather = false;
        Widgets.Enabled = false;
        # Unlocked, these are only defaults and any value already saved in a
        # profile wins (which left top sites and weather on).
        Locked = true;
      };
      # No Firefox Suggest (sponsored or not) in the URL bar dropdown.
      FirefoxSuggest = {
        WebSuggestions = false;
        SponsoredSuggestions = false;
        ImproveSuggest = false;
        Locked = false;
      };
    };

    profiles.zilch = {
      id = 0;
      isDefault = true;
      settings = {
        "custom.tabs.disableMiddleClickClose" = true;
        "custom.tabs.altArrowSwitchTabs" = true;
        "custom.sidebar.hideLauncherButtons" = true;
        "custom.tabs.hideScrollbar" = true;

        # Native vertical tabs on the left, collapsed until hovered.
        "sidebar.revamp" = true;
        "sidebar.verticalTabs" = true;
        "sidebar.position_start" = true;
        "sidebar.visibility" = "expand-on-hover";
        "sidebar.main.tools" = "";
        "sidebar.animation.expand-on-hover.duration-ms" = 250;
        "sidebar.animation.expand-on-hover.delay-duration-ms" = 100;

        # Pin the toolbar layout. Turning on vertical tabs
        # otherwise scrambles it on first run (Forward/Back end up reversed
        # after the URL bar).
        "browser.toolbarbuttons.introduced.sidebar-button" = true;
        "browser.uiCustomization.state" = builtins.toJSON {
          placements = {
            nav-bar = [
              "back-button"
              "forward-button"
              "stop-reload-button"
              "vertical-spacer"
              "urlbar-container"
              "downloads-button"
              "unified-extensions-button"
              "ublock0_raymondhill_net-browser-action"
            ];
            vertical-tabs = [ "tabbrowser-tabs" ];
            TabsToolbar = [ ];
            toolbar-menubar = [ "menubar-items" ];
            PersonalToolbar = [ "personal-bookmarks" ];
            unified-extensions-area = [
              "_446900e4-71c2-419f-a6a7-df9c091e268b_-browser-action"
              "pywalfox_frewacom_org-browser-action"
            ];
            widget-overflow-fixed-list = [ ];
          };
          seen = [
            "ublock0_raymondhill_net-browser-action"
            "_446900e4-71c2-419f-a6a7-df9c091e268b_-browser-action"
            "pywalfox_frewacom_org-browser-action"
            "developer-button"
            "screenshot-button"
            "reset-pbm-toolbar-button"
            "smartwindow-group-tabs-button"
            "ai-window-toggle"
          ];
          currentVersion = 26;
          newElementCount = 0;
        };

        "toolkit.legacyUserProfileCustomizations.stylesheets" = true;

        # Nothing on this system asks for dark mode, so Firefox follows the
        # light GTK theme. Force dark for the UI, menus and pages.
        "ui.systemUsesDarkTheme" = 1;
        "layout.css.prefers-color-scheme.content-override" = 0;
        "browser.theme.toolbar-theme" = 0;
        "browser.theme.content-theme" = 0;

        # Trending searches under the new tab search box.
        "browser.urlbar.trending.featureGate" = false;
        "browser.newtabpage.activity-stream.showSponsoredCheckboxes" = false;
        # Same as the FirefoxHome policy, but also covering the prefs the
        # newer (Nova) new tab layout reads.
        "browser.newtabpage.activity-stream.feeds.topsites" = false;
        "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
        "browser.newtabpage.activity-stream.showSponsored" = false;
        "browser.newtabpage.activity-stream.feeds.section.topstories" = false;
        "browser.newtabpage.activity-stream.feeds.section.highlights" = false;
        "browser.newtabpage.activity-stream.showWeather" = false;
        "browser.newtabpage.activity-stream.system.showWeather" = false;
        "browser.newtabpage.activity-stream.widgets.weather.enabled" = false;
        "browser.newtabpage.activity-stream.widgets.system.weather.enabled" = false;
        "browser.newtabpage.activity-stream.widgets.enabled" = false;
        "browser.newtabpage.activity-stream.widgets.system.enabled" = false;
        # Otherwise shows an empty "place your bookmarks here" bar on new tabs.
        "browser.toolbars.bookmarks.visibility" = "never";
      };
      userChrome = builtins.readFile ./firefox/userChrome.css;
      # theme.css (the wallpaper palette) is linked in below. @import must come
      # first and can't sit inside @-moz-document.
      userContent = ''
        @import "theme.css";
        @-moz-document url-prefix("about:"), url-prefix("chrome:") {
        ${builtins.readFile ./firefox/userContent.css}
        }
      '';
    };
  };

  home.file."${config.programs.firefox.configPath}/${config.programs.firefox.profiles.zilch.path}/chrome/theme.css".source =
    config.lib.file.mkOutOfStoreSymlink "${config.theme.dir}/firefox.css";

  theme.templates.firefox = {
    input = ./theme/templates/firefox.css;
    output = "${config.theme.dir}/firefox.css";
  };
  # Pywalfox maps colour slots by position: see the template.
  theme.templates.pywalfox = {
    input = ./theme/templates/wal-colors.json;
    output = "${config.xdg.cacheHome}/wal/colors.json";
    postHook = "pywalfox update";
  };

  home.sessionVariables.BROWSER = "firefox";
}
