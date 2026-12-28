{ config, pkgs, ... }:
{
  # Use a static system user instead of DynamicUser so sops-nix can assign secret ownership.
  users.groups.clash2sfa = { };
  users.users.clash2sfa = {
    isSystemUser = true;
    group = "clash2sfa";
  };

  sops.secrets."clash2sfa/tailscale_auth_key" = { };

  sops.templates."clash2sfa.env" = {
    content = ''
      TAILSCALE_AUTH_KEY=${config.sops.placeholder."clash2sfa/tailscale_auth_key"}
    '';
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
      ExecStart = "${pkgs.clash2sfa}/bin/clash2sfa";
      # Defaults to 127.0.0.1:18765; override HOST/PORT or TAILSCALE_AUTH_KEY here if needed.
      EnvironmentFile = config.sops.templates."clash2sfa.env".path;
      User = "clash2sfa";
      Restart = "on-failure";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
    };
  };

  services.caddy.tailscale.subpaths."/tools/clash2sfa" = ''
    reverse_proxy 127.0.0.1:18765
  '';
}
