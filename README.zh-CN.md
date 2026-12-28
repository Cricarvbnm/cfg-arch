# cfg-arch

[English](README.md) | [简体中文](README.zh-CN.md)

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![CI](https://github.com/Cricarvbnm/cfg-arch/actions/workflows/ci.yml/badge.svg)](https://github.com/Cricarvbnm/cfg-arch/actions/workflows/ci.yml)
[![Nix Flake](https://img.shields.io/badge/Nix-Flake-5277C3?logo=nixos&logoColor=white)](flake.nix)

基于 **Nix Flake**、**system-manager** 与 **sops-nix** 的 **Arch Linux** Homelab 服务声明式配置。

无需把整个系统切换为 NixOS，即可用 Nix 可复现、可回滚地管理 systemd 服务、系统用户与加密密钥，同时保留 Arch Linux 作为宿主发行版。

## 架构概览

```mermaid
flowchart LR
    CFG["cfg-arch（host.nix + modules/）"] --> SM["system-manager"]
    SOPS["sops-nix（secrets/*）"] --> SM
    ANI["ani-stack（flake input）"] --> SM
    C2S["clash2sfa（flake input）"] --> SM
    NAV["nav-ui（flake input）"] --> SM
    SM --> SVC0["caddy.service（Caddy + nav-ui）"]
    SM --> SVC1["ani-stack.service（Docker Compose）"]
    SM --> SVC2["clash2sfa.service（127.0.0.1:18765）"]
    SM --> SVC3["stash.service"]
```

## 快速上手 / 复刻到你的主机

1. **前置条件**：
   - 已安装 Nix 并启用 `flakes` 与 `nix-command`。
   - 将你的 `age` 私钥放到 `/etc/sops/age/keys.txt`。
   - 存储挂载点就绪（默认 `/storage` 与 `/storage/torrent`），且已安装并启用 `docker.service`。
2. **修改个人参数与密钥**：
   - 在 [host.nix](host.nix) 中修改 `media` UID/GID 与挂载/存储路径。
   - 在 [.sops.yaml](.sops.yaml) 中替换为你的 `age` 公钥。
   - 使用 `sops` 重新加密 `secrets/secrets.yaml` 和 `secrets/topology.yaml`：
     - `secrets/secrets.yaml`：YAML 格式的密钥，运行时通过 `sops.templates` 渲染到 `/run/secrets/rendered/*.env`。
     - `secrets/topology.yaml`：通过 `/topology.yaml` 提供的私有拓扑配置。
     - Caddy 路由按模块通过 `services.caddy.tailscale.{subpaths,ports}` 就近声明，并引用 `{$TS_HOST}`、`{$TS_DOMAIN}`、`{$NAV_UI_ROOT}` 与 `{$NAV_TOPOLOGY_DIR}`，使生成的 Caddyfile 与密钥及 Nix store 哈希解耦。
     - 若使用 Tailscale HTTPS 证书，请在 `/etc/default/tailscaled` 中设置 `TS_PERMIT_CERT_UID=caddy`。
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
3. **应用配置**：
   ```bash
   nix develop
   sudo system-manager switch --flake .
   ```

> **提示**：通过 Caddy 等反向代理挂载 `clash2sfa` 到子路径时，请在反代层剥离前缀（如 `handle_path /tools/clash2sfa/*`），因为 `clash2sfa` 在 `/` 提供 Web UI、在 `/profile` 提供订阅转换接口。

## 常用命令

```bash
nix fmt                                     # 格式化 Nix 文件
nix fmt -- --ci                             # 检查 Nix 格式化（CI 模式）
nix flake check                             # 校验 Flake 求值
nix build .#systemConfigs.default --no-link # 构建 system-manager 派生
nix flake update                            # 更新 Flake 依赖
sops secrets/secrets.yaml                   # 编辑加密配置
```

## 关联项目

- [ani-stack](https://github.com/Cricarvbnm/ani-stack) — 极简 Docker/Podman Compose 追番下载与播放套件
- [clash2sfa](https://github.com/Cricarvbnm/clash2sfa) — 自托管 Clash YAML → sing-box（1.14+）订阅转换服务
- [nav-ui](https://github.com/Cricarvbnm/nav-ui) — 交互式 Homelab 服务拓扑导航页

## 许可证

[MIT](LICENSE)
