{ config, lib, ... }:
let
  cfg = config.services.caddy.tailscale;
  renderSubpath = path: directives: ''
    redir ${path} ${path}/ 308
    handle_path ${path}/* {
      ${directives}
    }
  '';
in
{
  options.services.caddy.tailscale = {
    host = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Short Tailscale hostname (or Caddy `{$ENV}` placeholder) redirected to HTTPS.";
    };

    domain = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Full Tailscale MagicDNS domain (or Caddy `{$ENV}` placeholder) for HTTPS virtual hosts.";
    };

    subpaths = lib.mkOption {
      type = lib.types.attrsOf lib.types.lines;
      default = { };
      description = "Subpath prefix (e.g. `\"/tools/clash2sfa\"`) to Caddyfile directives under `handle_path <prefix>/*`, with a 308 redirect from `<prefix>` to `<prefix>/`.";
    };

    ports = lib.mkOption {
      type = lib.types.attrsOf lib.types.lines;
      default = { };
      description = "HTTPS port (as string) to Caddyfile directives for `https://<domain>:<port>`.";
    };
  };

  config = lib.mkIf (config.services.caddy.enable && cfg.domain != null) {
    services.caddy.virtualHosts =
      lib.optionalAttrs (cfg.host != null) {
        "http://${cfg.host}" = {
          logFormat = lib.mkDefault null;
          extraConfig = ''
            redir https://${cfg.domain}{uri} 308
          '';
        };
      }
      // {
        "${cfg.domain}" = {
          logFormat = lib.mkDefault null;
          extraConfig = lib.concatStringsSep "\n" (lib.mapAttrsToList renderSubpath cfg.subpaths);
        };
      }
      // lib.mapAttrs' (
        port: directives:
        lib.nameValuePair "https://${cfg.domain}:${port}" {
          logFormat = lib.mkDefault null;
          extraConfig = directives;
        }
      ) cfg.ports;
  };
}
