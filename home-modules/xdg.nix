{
  pkgs,
  lib,
  config,
  ...
}:
let
  home = config.home.homeDirectory;
in
{
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
      xdg-desktop-portal-hyprland
    ];

    config.common.default = [
      "hyprland"
      "gtk"
    ];
  };

  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    documents = "${home}/documents";
    download = "${home}/downloads";
    music = "${home}/sound/music";
    pictures = "${home}/images";
    videos = "${home}/videos";
    desktop = null;
    publicShare = null;
    templates = null;
    extraConfig = {
      "XDG_PROJECTS_DIR" = "${home}/projects";
      "XDG_REPOS_DIR" = "${home}/repos";
      "XDG_CONFIG_HOME" = "${home}/.config";
      "XDG_CACHE_HOME" = "${home}/.local/cache";
      "XDG_DATA_HOME" = "${home}/.local/share";
      "XDG_STATE_HOME" = "${home}/.local/state";
    };
  };
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "application/extension-ply" = "io.github.nokse22.Exhibit.desktop";
      "application/json" = "org.gnome.TextEditor.desktop";
      "application/pdf" = "org.gnome.Papers.desktop";
      "image/png" = "org.gnome.Loupe.desktop";
      "image/x-adobe-dng" = "org.gnome.Loupe.desktop";
      "message/rfc822" = "org.gnome.TextEditor.desktop";
      "text/html" = "firefox.desktop";
      "text/plain" = "org.gnome.TextEditor.desktop";
      "text/x-chdr" = "org.gnome.TextEditor.desktop";
      "x-scheme-handler/about" = "firefox.desktop";
      "x-scheme-handler/http" = "firefox.desktop";
      "x-scheme-handler/https" = "firefox.desktop";
      "x-scheme-handler/unknown" = "firefox.desktop";
      # Declared so Claude Code sees it registered and does not rewrite this file itself.
      "x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
    };
  };
  xdg.configFile."mimeapps.list".force = true;
}
