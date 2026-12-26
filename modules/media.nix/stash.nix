{ pkgs, host, ... }:
{
  systemd.services.stash = rec {
    description = "Stash Media Manager";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = wants;
    # Required for generating video previews, sprites, and thumbnails.
    path = [ pkgs.ffmpeg ];
    unitConfig = {
      # Fail fast if storage is unmounted rather than writing to the root filesystem.
      RequiresMountsFor = host.storage.root;
      AssertPathIsMountPoint = host.storage.root;
    };
    serviceConfig = {
      User = "media";
      # Keep created files and state group-writable for other members of `media`.
      UMask = "0002";
      StateDirectory = "stash";
      StateDirectoryMode = "0775";
      # The `media` system user has no login home directory.
      Environment = [ "HOME=/var/lib/stash" ];
      ExecStart = "${pkgs.stash}/bin/stash --nobrowser --config /var/lib/stash/config.yml";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
