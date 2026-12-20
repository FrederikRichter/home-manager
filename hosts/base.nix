{ pkgs, lib, ... }:

{
  imports = [
    ../modules
  ];

  programs.home-manager.enable = true;

  home = {
    username = "frederik";
    homeDirectory = "/home/frederik";
    stateVersion = lib.mkDefault "25.11";

    packages = with pkgs; [
      android-tools
      ausweisapp
      bash
      blender
      btop
      bubblewrap
      codex
      coreutils
      dconf
      discord
      dosfstools
      fastfetch
      ffmpeg-full
      fzf
      gnumake
      gtrash
      helium
      htop
      hugo
      libnotify
      libreoffice-qt
      libsecret
      lm_sensors
      fluxer-bin
      localsend
      loupe
      nemo
      nixvim
      ntfs3g
      overskride
      pavucontrol
      pi-coding-agent
      powertop
      qalculate-qt
      ripgrep
      rquickshare
      signal-desktop
      spotify
      swayidle
      transmission_4
      tree
      typst
      udiskie
      unrar
      unzip
      saleae-logic-2
      usbutils
      vlc
      wakeonlan
      wget
      wl-clipboard
      wofi
      yt-dlp
      youtube-tui
      zathura
      zig
      zotero
    ];



    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
      XDG_SESSION_TYPE = "wayland";
      XDG_CURRENT_DESKTOP = "Hyprland";
      XDG_SESSION_DESKTOP = "Hyprland";
      GSK_RENDERER = "ngl";
      WEBKIT_DISABLE_COMPOSITING_MODE = "1";
    };
  };

  # Apply nixpkgs config to user-level nix commands.
  xdg.configFile."nixpkgs/config.nix".text = ''
    {
      allowUnfree = true;
      permittedInsecurePackages = [ "firefox-esr-140-bin-unwrapped-140.17.0esr" ];
    }
  '';
}
