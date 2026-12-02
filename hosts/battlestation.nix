{ config, pkgs, lib, ... }:

let
  xiaomi = {
    output = "desc:Xiaomi Corporation Mi Monitor 5744900021637";
    mode = "highres";
    position = "auto";
    scale = 1;
    bitdepth = 10;
    cm = "hdr";
    vrr = 1;
    brightness = 1.0;
    sdrsaturation = 1.0;
    sdr_min_luminance = 0.02;
    sdr_max_luminance = 400;
    max_luminance = 1000;
  };
in
{
  hyprland.enable = true;

  wayland.windowManager.hyprland.settings = {
    env = [
      { _args = [ "LIBVA_DRIVER_NAME" "nvidia" ]; }
      { _args = [ "__GLX_VENDOR_LIBRARY_NAME" "nvidia" ]; }
      { _args = [ "NVD_BACKEND" "direct" ]; }
    ];

    monitor = [
      xiaomi
      config.hyprland.tvPreset
    ];
  };

  programs.mpv.config.hwdec = "nvdec";
  programs.foot.settings.main.font = lib.mkForce "monospace:size=16";

  home.packages = with pkgs; [
    prismlauncher
    r2modman
    xournalpp
  ];

  xdg.mimeApps = {
    defaultApplications."x-scheme-handler/ror2mm" = "r2modman.desktop";
    associations.added."application/pdf" = [ "com.github.xournalpp.xournalpp.desktop" ];
  };

  home.stateVersion = "24.05";
}

