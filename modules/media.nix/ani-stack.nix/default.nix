{
  config,
  lib,
  pkgs,
  ani-stack,
  host,
  ...
}:
let
  overrideYml = import ./override.nix {
    inherit pkgs host;
    proxyEnvPath = config.sops.templates."proxy.env".path;
  };
  composeArgs = lib.escapeShellArgs [
    "-p"
    "ani-stack"
    "-f"
    "${ani-stack}/compose.yml"
    "-f"
    "${overrideYml}"
    "--env-file"
    host.aniStack.envFile
  ];
in
{
  sops.secrets = {
    "proxy/url" = { };
    "proxy/no_proxy" = { };
  };

  sops.templates."proxy.env" = {
    content = ''
      HTTP_PROXY=${config.sops.placeholder."proxy/url"}
      HTTPS_PROXY=${config.sops.placeholder."proxy/url"}
      ALL_PROXY=${config.sops.placeholder."proxy/url"}
      NO_PROXY=${config.sops.placeholder."proxy/no_proxy"}
      http_proxy=${config.sops.placeholder."proxy/url"}
      https_proxy=${config.sops.placeholder."proxy/url"}
      all_proxy=${config.sops.placeholder."proxy/url"}
      no_proxy=${config.sops.placeholder."proxy/no_proxy"}
    '';
    owner = "root";
    group = "root";
    mode = "0400";
    restartUnits = [ "ani-stack.service" ];
  };

  systemd.services.ani-stack = {
    description = "ani-stack Anime Media Stack (Docker Compose)";
    wantedBy = [ "multi-user.target" ];
    requires = [ "docker.service" ];
    wants = [
      "network-online.target"
      "sops-install-secrets.service"
    ];
    after = [
      "network-online.target"
      "docker.service"
      "sops-install-secrets.service"
    ];
    unitConfig = {
      # Ensure storage mounts exist and fail fast instead of writing into an unmounted rootfs.
      RequiresMountsFor = [
        host.storage.root
        host.storage.torrent
      ];
      AssertPathIsMountPoint = [
        host.storage.root
        host.storage.torrent
      ];
    };
    serviceConfig = {
      # `up -d`/`down` avoids keeping a CLI log-streamer resident and works cleanly with
      # container `restart: unless-stopped`; `oneshot` also defaults to infinite start timeout.
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.docker-compose}/bin/docker-compose ${composeArgs} up -d --remove-orphans";
      ExecStop = "${pkgs.docker-compose}/bin/docker-compose ${composeArgs} down";
    };
  };

  services.caddy.tailscale.ports = {
    # Jellyfin Media Server
    "18096" = "reverse_proxy 127.0.0.1:8096";
    # qBittorrent WebUI
    "19897" = ''
      reverse_proxy 127.0.0.1:9897 {
        header_up Host 127.0.0.1:9897
        header_up -Origin
        header_up -Referer
      }
    '';
    # ANI-RSS Auto Anime Downloader
    "17789" = "reverse_proxy 127.0.0.1:7789";
    # PeerBanHelper Anti-Leech
    "19898" = "reverse_proxy 127.0.0.1:9898";
  };
}
