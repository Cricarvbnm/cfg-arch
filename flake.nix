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
    clash2sfa = {
      url = "github:Cricarvbnm/clash2sfa";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nav-ui = {
      url = "github:Cricarvbnm/nav-ui";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      system-manager,
      sops-nix,
      ani-stack,
      clash2sfa,
      nav-ui,
      ...
    }:
    let
      system = "x86_64-linux";
      host = import ./host.nix;
      overlays = [
        clash2sfa.overlays.default
        nav-ui.overlays.default
      ];
      pkgs = import nixpkgs {
        inherit system overlays;
      };
    in
    {
      formatter.${system} = pkgs.nixfmt-tree;

      systemConfigs.default = system-manager.lib.makeSystemConfig {
        inherit overlays;
        specialArgs = { inherit ani-stack host; };
        modules = [
          {
            nixpkgs.hostPlatform = system;
          }
          sops-nix.nixosModules.sops
          ./modules/core.nix
          ./modules/caddy.nix
          ./modules/tools.nix
          ./modules/media.nix
        ];
      };

      checks.${system} = {
        system-config = self.systemConfigs.default;

        formatting = pkgs.runCommand "check-formatting" { nativeBuildInputs = [ pkgs.nixfmt ]; } ''
          find ${self} -type f -name '*.nix' -exec nixfmt --check {} +
          touch $out
        '';

        deadnix = pkgs.runCommand "check-deadnix" { nativeBuildInputs = [ pkgs.deadnix ]; } ''
          deadnix --fail ${self}
          touch $out
        '';

        statix = pkgs.runCommand "check-statix" { nativeBuildInputs = [ pkgs.statix ]; } ''
          statix check ${self}
          touch $out
        '';
      };

      devShells.${system}.default = import ./shell.nix {
        inherit pkgs;
        systemManager = system-manager.packages.${system}.default;
      };
    };
}
