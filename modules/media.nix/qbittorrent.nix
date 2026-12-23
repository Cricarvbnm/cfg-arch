{ pkgs, ... }:
{
  systemd.services.qbittorrent = {
    description = "qBittorrent-nox BitTorrent daemon";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [
      "network-online.target"
      "nss-lookup.target"
    ];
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
      StateDirectory = "qbittorrent";
      StateDirectoryMode = "0775";
      Environment = [
        "HOME=/var/lib/qbittorrent"
        "XDG_CONFIG_HOME=/var/lib/qbittorrent/config"
        "XDG_DATA_HOME=/var/lib/qbittorrent/data"
        "XDG_CACHE_HOME=/var/lib/qbittorrent/cache"
      ];
      ExecStart = "${pkgs.qbittorrent-nox}/bin/qbittorrent-nox";
      Restart = "on-failure";
      RestartSec = 5;
      TimeoutStopSec = 1800;
    };
  };
}
