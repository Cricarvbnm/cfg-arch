{ pkgs, ... }:
{
  systemd.services.stash = rec {
    description = "Stash Media Manager";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = wants;
    path = [ pkgs.ffmpeg ];
    unitConfig = {
      RequiresMountsFor = "/storage";
      AssertPathIsMountPoint = "/storage";
    };
    serviceConfig = {
      User = "media";
      Group = "media";
      UMask = "0002";
      StateDirectory = "stash";
      StateDirectoryMode = "0775";
      Environment = [ "HOME=/var/lib/stash" ];
      ExecStart = "${pkgs.stash}/bin/stash --nobrowser --config /var/lib/stash/config.yml";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
