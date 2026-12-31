{ pkgs, systemManager }:
pkgs.mkShellNoCC {
  packages = with pkgs; [
    systemManager
    sops
    age
    nixfmt
    deadnix
    statix
  ];
}
