{
  description = "My First NixOS Flake";

  inputs = {
    space-penguin = {
      url = "github:PlepperGuy/space-penguin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Do not set inputs.nixpkgs.follows so nix-community.cachix.org binary cache hits
    nixpkgs-xr.url = "github:nix-community/nixpkgs-xr";
    lazyflakes = {
      url = "github:MaJDa-sh/lazyflakes";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs.url = "git+https://github.com/NixOS/nixpkgs?ref=nixos-unstable&shallow=1";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
    # Keep release branch & its pinned nixpkgs so prebuilt kernels hit binary cache
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
  };

  outputs = { self, nixpkgs, home-manager, nix-cachyos-kernel, ... }@inputs: {
    nixosConfigurations = {
      ZeteonMK3 = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          
          { _module.args.space-penguin = inputs.space-penguin; }
          { _module.args.nixpkgs-xr = inputs.nixpkgs-xr; }
          ({ pkgs, ... }: { environment.systemPackages = [ inputs.lazyflakes.packages.${pkgs.stdenv.hostPlatform.system}.default ]; })
{
            nixpkgs.overlays = [ nix-cachyos-kernel.overlays.pinned ];
          }
          ./hardware-configuration.nix
          ./configuration.nix ./nix-speed.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "backup";
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.users.zeptic = import ./home.nix;
          }
        ];
      };
    };
  };
}
