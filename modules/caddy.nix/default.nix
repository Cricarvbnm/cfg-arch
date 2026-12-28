{
  config,
  lib,
  pkgs,
  nixosModulesPath,
  ...
}:
{
  imports = [
    (nixosModulesPath + "/services/web-servers/caddy")
    ./tailscale.nix
  ];

  # Upstream NixOS module pins caddy to static UID/GID 239 (config.ids.{uids,gids}.caddy).
  # Clear them so userborn preserves dynamically allocated IDs on existing hosts.
  users.users.caddy = {
    isSystemUser = true;
    uid = lib.mkForce null;
  };
  users.groups.caddy.gid = lib.mkForce null;

  sops.secrets = {
    "tailscale/host" = { };
    "tailscale/tailnet" = { };
    "topology.yaml" = {
      sopsFile = ../../secrets/topology.yaml;
      format = "binary";
      owner = "root";
      group = "caddy";
      mode = "0440";
    };
  };

  sops.templates."caddy.env" = {
    content = ''
      TS_HOST=${config.sops.placeholder."tailscale/host"}
      TS_DOMAIN=${config.sops.placeholder."tailscale/host"}.${config.sops.placeholder."tailscale/tailnet"}
    '';
    owner = config.services.caddy.user;
    group = config.services.caddy.group;
    mode = "0400";
    restartUnits = [ "caddy.service" ];
  };

  services.caddy = {
    enable = true;
    environmentFile = config.sops.templates."caddy.env".path;

    tailscale = {
      host = "{$TS_HOST}";
      domain = "{$TS_DOMAIN}";
    };

    virtualHosts."{$TS_DOMAIN}".extraConfig = ''
      encode zstd gzip

      handle /topology.yaml {
        root * {$NAV_TOPOLOGY_DIR}
        file_server
        header Cache-Control "no-store"
      }

      handle {
        root * {$NAV_UI_ROOT}
        file_server
      }
    '';
  };

  systemd.services.caddy = rec {
    # tailscaled serves *.ts.net certificates when TS_PERMIT_CERT_UID=caddy is set in /etc/default/tailscaled.
    wants = [
      "sops-install-secrets.service"
      "tailscaled.service"
    ];
    after = wants;

    # Expanded inside the generated Caddyfile via {$NAV_UI_ROOT} and {$NAV_TOPOLOGY_DIR}
    # so Nix store paths stay decoupled from runtime secrets.
    environment = {
      NAV_UI_ROOT = "${pkgs.nav-ui}";
      NAV_TOPOLOGY_DIR = builtins.dirOf config.sops.secrets."topology.yaml".path;
    };
  };
}
