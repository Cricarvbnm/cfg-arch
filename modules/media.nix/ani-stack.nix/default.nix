{
  config,
  pkgs,
  ani-stack,
  host,
  ...
}:
let
  overrideYml = import ./override.nix {
    inherit pkgs host;
    proxyEnvPath = config.sops.secrets."proxy-env".path;
  };
  composeArgs = "-p ani-stack -f ${ani-stack}/compose.yml -f ${overrideYml} --env-file ${host.aniStack.envFile}";
in
{
  sops.secrets."proxy-env" = {
    sopsFile = ../../../secrets/proxy.env;
    format = "binary";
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
      RequiresMountsFor = "${host.storage.root} ${host.storage.torrent}";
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
      ExecStart = "${pkgs.docker-compose}/bin/docker-compose ${composeArgs} up -d";
      ExecStop = "${pkgs.docker-compose}/bin/docker-compose ${composeArgs} down";
    };
  };
}
