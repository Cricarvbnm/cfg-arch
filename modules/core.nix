{
  # Arch Linux is outside system-manager's default distro allowlist.
  system-manager.allowAnyDistro = true;

  # sops-nix expects NixOS's built-in `keys` group to exist.
  users.groups.keys = { };

  # Standard host location for the age private key used by sops-nix at activation time.
  sops.age.keyFile = "/etc/sops/age/keys.txt";
}
