{ config, pkgs, ... }:
{
  users.groups.clash2sfa = { };
  users.users.clash2sfa = {
    isSystemUser = true;
    group = "clash2sfa";
  };

  sops.secrets."clash2sfa-env" = {
    sopsFile = ../../secrets/clash2sfa.env;
    format = "binary";
    owner = "clash2sfa";
    group = "clash2sfa";
    mode = "0400";
    restartUnits = [ "clash2sfa.service" ];
  };

  systemd.services.clash2sfa = rec {
    description = "Clash to sing-box (SFA) subscription converter";
    wantedBy = [ "multi-user.target" ];
    wants = [
      "network-online.target"
      "sops-install-secrets.service"
    ];
    after = wants;

    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.clash2sfa}/bin/clash2sfa";
      EnvironmentFile = config.sops.secrets."clash2sfa-env".path;
      Environment = [
        "HOST=127.0.0.1"
        "PORT=18765"
      ];
      User = "clash2sfa";
      Group = "clash2sfa";
      Restart = "on-failure";
      RestartSec = 3;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
    };
  };
}
