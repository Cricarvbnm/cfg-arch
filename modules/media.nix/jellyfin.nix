{ config, pkgs, ... }:
let
  fontsConf = pkgs.writeText "jellyfin-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <dir>/storage/fonts</dir>
      <dir>${pkgs.dejavu_fonts.minimal}</dir>
      <include ignore_missing="yes">${pkgs.fontconfig.out}/etc/fonts/conf.d</include>
      <cachedir>/var/cache/jellyfin/fontconfig</cachedir>
    </fontconfig>
  '';
in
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
      Environment = [
        "FONTCONFIG_FILE=${fontsConf}"
      ];
      EnvironmentFile = config.sops.secrets."proxy-env".path;
      # pkgs.jellyfin wrapper already supplies --ffmpeg and --webdir.
      ExecStart = "${pkgs.jellyfin}/bin/jellyfin --datadir /var/lib/jellyfin --configdir /var/lib/jellyfin/config --logdir /var/lib/jellyfin/log --cachedir /var/cache/jellyfin";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
