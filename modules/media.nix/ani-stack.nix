{
  config,
  pkgs,
  ani-stack,
  ...
}:
let
  overrideYml = pkgs.writeText "ani-stack-override.yml" ''
    services:
      qbittorrent:
        volumes:
          - /storage/media/video/Anime:/archive
      jellyfin:
        env_file:
          - ${config.sops.secrets."proxy-env".path}
        devices:
          - /dev/dri:/dev/dri
  '';
  composeArgs = "-p ani-stack -f ${ani-stack}/compose.yml -f ${overrideYml} --env-file /storage/media/ani-stack/.env";
in
{
  sops.secrets."proxy-env" = {
    sopsFile = ../../secrets/proxy.env;
    format = "binary";
    owner = "media";
    group = "media";
    mode = "0440";
    restartUnits = [ "ani-stack.service" ];
  };

  systemd.services.ani-stack = {
    description = "ani-stack Anime Media Stack (Podman Compose)";
    wantedBy = [ "multi-user.target" ];
    wants = [
      "network-online.target"
      "sops-install-secrets.service"
      "user@1000.service"
    ];
    after = [
      "network-online.target"
      "sops-install-secrets.service"
      "user@1000.service"
    ];
    unitConfig = {
      RequiresMountsFor = "/storage /storage/torrent";
      AssertPathIsMountPoint = [
        "/storage"
        "/storage/torrent"
      ];
    };
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "alec";
      Group = "media";
      Environment = [
        "HOME=/home/alec"
        "XDG_RUNTIME_DIR=/run/user/1000"
        "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
      ];
      ExecStart = "${pkgs.podman-compose}/bin/podman-compose ${composeArgs} up -d";
      ExecStop = "${pkgs.podman-compose}/bin/podman-compose ${composeArgs} down";
      TimeoutStartSec = 300;
      TimeoutStopSec = 120;
    };
  };
}
