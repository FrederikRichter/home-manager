{ config, lib, ... }:
{
  # The stocks plugin (source in ./noctalia-stocks/plugin), installed into
  # Noctalia's built-in "local" plugin source (~/.local/share/noctalia/plugins/).
  # Noctalia discovers every directory there containing a plugin.toml, so no
  # plugin source needs configuring. It is enabled and placed on the bar via
  # the programs.noctalia.settings below.
  xdg.dataFile."noctalia/plugins/stocks".source = ./noctalia-stocks/plugin;

  programs.noctalia = {
    enable = true;
    systemd.enable = true;

    settings = {
      bar.widgets = {
        concave_edge_corners = false;
        end = [
          "stocks"
          "sysmon"
          "notifications"
          "clipboard"
          "volume"
          "battery"
          "network"
          "bluetooth"
          "date"
          "tray"
          "control-center"
        ];
        margin_edge = 10;
        margin_ends = 10;
        position = "bottom";
        scale = 1.15;
      };

      dock.background_opacity = 1.0;

      location.auto_locate = true;

      notification.background_opacity = 1.0;

      osd.background_opacity = 1.0;

      # Enable the local stocks plugin installed at the top of this file.
      plugins.enabled = [ "frederik/stocks" ];

      shell = {
        ui_scale = 1.1;

        launcher.default_view = "all";

        screenshot = {
          copy_to_clipboard = true;
          directory = config.xdg.userDirs.pictures;
          save_to_file = true;
        };
      };

      theme = {
        builtin = "Catppuccin";
        mode = "dark";
        wallpaper_scheme = "m3-content";
      };

      wallpaper.default.path = "${config.stylix.image}";

      widget = {
        control-center = {
          custom_image = "${../assets/icons/nixos.svg}";
          custom_image_colorize = true;
          glyph = "";
        };

        # Bar widget provided by the frederik/stocks plugin (see
        # ./noctalia-stocks/plugin). `type` selects the plugin entry.
        stocks.type = "frederik/stocks:stocks";

        sysmon = {
          highlight_color = "primary";
          show_value = true;
          visualization = "none";
        };

        tray.drawer = true;

        volume.mute_color = "primary";
      };
    };
  };
}
