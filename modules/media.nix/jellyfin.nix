{ config, pkgs, ... }:
{
  sops.secrets."proxy-env" = {
    sopsFile = ../../secrets/proxy.env;
    format = "binary";
    owner = "media";
    group = "media";
    mode = "0440";
    restartUnits = [ "jellyfin.service" ];
  };

  systemd.services.jellyfin = rec {
    description = "Jellyfin Media Server";
    wantedBy = [ "multi-user.target" ];
    wants = [
      "network-online.target"
      "sops-install-secrets.service"
    ];
    after = wants;
    unitConfig = {
      RequiresMountsFor = "/storage /storage/torrent";
      AssertPathIsMountPoint = [
        "/storage"
        "/storage/torrent"
      ];
    };
    serviceConfig = {
      User = "media";
      Group = "media";
      UMask = "0002";
      StateDirectory = "jellyfin";
      StateDirectoryMode = "0775";
      CacheDirectory = "jellyfin";
      CacheDirectoryMode = "0775";
      ReadOnlyPaths = [ "/storage" ];
      EnvironmentFile = config.sops.secrets."proxy-env".path;
      # pkgs.jellyfin wrapper already supplies --ffmpeg and --webdir.
      ExecStart = "${pkgs.jellyfin}/bin/jellyfin --datadir /var/lib/jellyfin --configdir /var/lib/jellyfin/config --logdir /var/lib/jellyfin/log --cachedir /var/cache/jellyfin";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
