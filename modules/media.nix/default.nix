{ host, ... }:
{
  imports = [
    ./ani-stack.nix
    ./stash.nix
  ];

  # Shared static identity so host media services and container bind mounts agree on ownership.
  users.groups.media = {
    gid = host.media.gid;
  };
  users.users.media = {
    isSystemUser = true;
    uid = host.media.uid;
    group = "media";
  };
}
