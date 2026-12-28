# cfg-arch

[English](README.md) | [简体中文](README.zh-CN.md)

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![CI](https://github.com/Cricarvbnm/cfg-arch/actions/workflows/ci.yml/badge.svg)](https://github.com/Cricarvbnm/cfg-arch/actions/workflows/ci.yml)
[![Nix Flake](https://img.shields.io/badge/Nix-Flake-5277C3?logo=nixos&logoColor=white)](flake.nix)

Declarative homelab service configuration for **Arch Linux** built with **Nix Flake**, **system-manager**, and **sops-nix**.

Instead of switching the entire OS to NixOS, `system-manager` manages systemd units, system users, and encrypted secrets reproducibly with rollbacks, while keeping Arch Linux as the base distro.

## Architecture

```mermaid
flowchart LR
    CFG["cfg-arch (host.nix + modules/)"] --> SM["system-manager"]
    SOPS["sops-nix (secrets/*)"] --> SM
    ANI["ani-stack (flake input)"] --> SM
    C2S["clash2sfa (flake input)"] --> SM
    NAV["nav-ui (flake input)"] --> SM
    SM --> SVC0["caddy.service (Caddy + nav-ui)"]
    SM --> SVC1["ani-stack.service (Docker Compose)"]
    SM --> SVC2["clash2sfa.service (127.0.0.1:18765)"]
    SM --> SVC3["stash.service"]
```

## Quick Start / Adapting for Your Host

1. **Prerequisites**:
   - Nix with `flakes` and `nix-command` enabled.
   - An `age` private key stored at `/etc/sops/age/keys.txt`.
   - Storage mounts ready (default: `/storage` and `/storage/torrent`) and `docker.service` installed and enabled.
2. **Customize host & secrets**:
   - Edit [host.nix](host.nix) for your `media` UID/GID and mount/storage paths.
   - Replace the `age` public key in [.sops.yaml](.sops.yaml) with your own.
   - Re-encrypt `secrets/secrets.yaml` and `secrets/topology.yaml` using `sops`:
     - `secrets/secrets.yaml`: YAML secrets rendered at runtime into `/run/secrets/rendered/*.env` via `sops.templates`.
     - `secrets/topology.yaml`: private topology data served at `/topology.yaml`.
     - Caddy routes are declared per-module via `services.caddy.tailscale.{subpaths,ports}` and reference `{$TS_HOST}`, `{$TS_DOMAIN}`, `{$NAV_UI_ROOT}`, and `{$NAV_TOPOLOGY_DIR}` so the generated Caddyfile stays decoupled from secrets and Nix store hashes.
     - If you use Tailscale HTTPS certificates, set `TS_PERMIT_CERT_UID=caddy` in `/etc/default/tailscaled`.
     ```yaml
     # secrets/secrets.yaml
     tailscale:
       host: my-host
       tailnet: tailxxxxxx.ts.net
     clash2sfa:
       tailscale_auth_key: tskey-auth-...
     proxy:
       url: http://127.0.0.1:7890
       no_proxy: 127.0.0.1,localhost
     ```
3. **Apply configuration**:
   ```bash
   nix develop
   sudo system-manager switch --flake .
   ```

> **Note**: When mounting `clash2sfa` behind a subpath reverse proxy (e.g. Caddy), strip the prefix (`handle_path /tools/clash2sfa/*`) because `clash2sfa` serves its UI at `/` and converted profiles at `/profile`.

## Common Commands

```bash
nix fmt                                     # Format Nix files
nix fmt -- --ci                             # Check Nix formatting (CI mode)
nix flake check                            # Validate flake evaluation
nix build .#systemConfigs.default --no-link # Build system-manager derivation
nix flake update                           # Update flake inputs
sops secrets/secrets.yaml                   # Edit encrypted secrets
```

## Related Projects

- [ani-stack](https://github.com/Cricarvbnm/ani-stack) — Minimal Docker/Podman Compose anime download and playback stack
- [clash2sfa](https://github.com/Cricarvbnm/clash2sfa) — Self-hosted Clash YAML to sing-box (1.14+) JSON converter
- [nav-ui](https://github.com/Cricarvbnm/nav-ui) — Interactive homelab service topology navigation UI

## License

[MIT](LICENSE)
