{
  sops.age.keyFile = "/etc/sops/age/keys.txt";

  # Shared static identity for media/download services.
  users.groups.media = {
    gid = 950;
  };
  users.users.media = {
    isSystemUser = true;
    uid = 950;
    group = "media";
  };
}
