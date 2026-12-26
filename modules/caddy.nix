{ config, pkgs, ... }:
let
  caddy = "${pkgs.caddy}/bin/caddy";
  args = "--config ${config.sops.secrets.caddyfile.path} --adapter caddyfile";
in
{
  users.groups.caddy = { };
  users.users.caddy = {
    isSystemUser = true;
    group = "caddy";
    # Nix defaults system users to /var/empty; Caddy falls back to $HOME
    # (.local/share/caddy, .config/caddy) when XDG_* variables are unset.
    home = "/var/lib/caddy";
  };

  sops.secrets.caddyfile = {
    sopsFile = ../secrets/Caddyfile;
    format = "binary";
    owner = "root";
    group = "caddy";
    mode = "0440";
    reloadUnits = [ "caddy.service" ];
  };

  sops.secrets."topology.yaml" = {
    sopsFile = ../secrets/topology.yaml;
    format = "binary";
    owner = "root";
    group = "caddy";
    mode = "0440";
  };

  systemd.services.caddy = rec {
    description = "Caddy web server";
    wantedBy = [ "multi-user.target" ];
    # tailscaled serves *.ts.net certificates when TS_PERMIT_CERT_UID=caddy is set in /etc/default/tailscaled.
    wants = [
      "network-online.target"
      "sops-install-secrets.service"
      "tailscaled.service"
    ];
    after = wants;

    serviceConfig = {
      Type = "notify";
      User = "caddy";
      StateDirectory = "caddy";
      Environment = [
        # Expanded inside the sops-encrypted Caddyfile via {$NAV_UI_ROOT} and {$NAV_TOPOLOGY_DIR}
        # so Nix store paths stay decoupled from encrypted config.
        "NAV_UI_ROOT=${pkgs.nav-ui}"
        "NAV_TOPOLOGY_DIR=${builtins.dirOf config.sops.secrets."topology.yaml".path}"
      ];

      ExecStart = "${caddy} run ${args}";
      ExecReload = "${caddy} reload ${args}";

      # Allow the unprivileged caddy user to bind ports 80 and 443.
      AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
      Restart = "on-failure";
    };
  };
}
