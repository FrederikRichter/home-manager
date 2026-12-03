{
  description = "Home Manager configuration by FrederikRichter";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim = {
      url = "github:FrederikRichter/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    helium = {
      url = "github:FrederikRichter/helium-browser-nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, ... }@inputs:
    let
      system = "x86_64-linux";

      pkgs-stable = import inputs.nixpkgs-stable {
        inherit system;
        config.allowUnfree = true;
      };

      overlays = with inputs; [
        helium.overlays.default
        nixvim.overlays.default
        # patches & temporary pins
        (_final: prev: {
          # Temporary pin: newest discord in nixpkgs-unstable is broken
          discord = pkgs-stable.discord;
          hyprland = prev.hyprland.overrideAttrs (oldAttrs: {
            patches = (oldAttrs.patches or [ ]) ++ [
              ./patches/hyprland-unified-hdr-brightness.patch
            ];
          });
          keepassxc = prev.keepassxc.overrideAttrs (oldAttrs: {
            patches = (oldAttrs.patches or [ ]) ++ [
              ./patches/keepassxc-nix-app-auth.patch
            ];
          });
        })
      ];

      pkgs = import nixpkgs {
        inherit system overlays;
        config = {
          allowUnfree = true;
          permittedInsecurePackages = [
            "firefox-esr-140-bin-unwrapped-140.17.0esr"
          ];
        };
      };

      mkHost = hostModule:
        inputs.home-manager.lib.homeManagerConfiguration {
          inherit pkgs;

          modules = [
            inputs.stylix.homeModules.stylix
            ./hosts/base.nix
            hostModule
          ];

          extraSpecialArgs = {
            inherit inputs;
          };
        };
    in
    {
      overlays.default = nixpkgs.lib.composeManyExtensions overlays;

      homeConfigurations = {
        ideapad = mkHost ./hosts/ideapad.nix;
        battlestation = mkHost ./hosts/battlestation.nix;
      };
    };
}

