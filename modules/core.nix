{
  sops.age.keyFile = "/etc/sops/age/keys.txt";

  # Shared static identity for media/download services (ready for Wave 2).
  users.groups.media = {
    gid = 950;
  };
  users.users.media = {
    isSystemUser = true;
    uid = 950;
    group = "media";
    home = "/var/lib/media";
  };
}
