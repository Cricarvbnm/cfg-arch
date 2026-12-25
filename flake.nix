{
  description = "Homelab services managed with Nix and system-manager";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    system-manager = {
      url = "github:numtide/system-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ani-stack = {
      url = "github:Cricarvbnm/ani-stack";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      system-manager,
      sops-nix,
      ani-stack,
      ...
    }:
    let
      system = "x86_64-linux";
      overlays = [ self.overlays.default ];
      pkgs = import nixpkgs {
        inherit system overlays;
      };
    in
    {
      overlays.default = final: _prev: {
        clash2sfa = final.callPackage ./pkgs/clash2sfa.nix { };
      };

      packages.${system} = {
        inherit (pkgs) clash2sfa;
        default = pkgs.clash2sfa;
      };

      systemConfigs.default = system-manager.lib.makeSystemConfig {
        inherit overlays;
        specialArgs = { inherit ani-stack; };
        modules = [
          {
            nixpkgs.hostPlatform = system;
            # Allow activation across non-NixOS distros and ensure the 'keys' group exists for sops-nix.
            system-manager.allowAnyDistro = true;
            users.groups.keys = { };
          }
          sops-nix.nixosModules.sops
          ./modules/core.nix
          ./modules/tools.nix
          ./modules/media.nix
        ];
      };

      devShells.${system}.default = import ./shell.nix {
        inherit pkgs;
        systemManager = system-manager.packages.${system}.default;
      };
    };
}
