{ config, ... }:
let
  uid = toString config.users.users.media.uid;
  gid = toString config.users.groups.media.gid;
in
{
  systemd.tmpfiles.rules = [
    "d /var/lib/ani-rss 0775 media media -"
  ];

  environment.etc."containers/systemd/ani-rss.container".text = ''
    [Unit]
    Description=ANI-RSS Auto Anime Downloader (Podman)
    After=network-online.target qbittorrent.service
    Wants=network-online.target
    RequiresMountsFor=/storage /storage/torrent
    AssertPathIsMountPoint=/storage
    AssertPathIsMountPoint=/storage/torrent

    [Container]
    Image=docker.io/wushuo894/ani-rss:latest
    ContainerName=ani-rss
    Network=host
    Environment=PUID=${uid}
    Environment=PGID=${gid}
    Environment=UMASK=002
    Environment=SERVER_PORT=7789
    Environment=CONFIG=/config
    Environment=TZ=Asia/Shanghai
    Environment=SWAGGER_ENABLED=false
    Environment=MCP_ENABLED=false
    Environment=JAVA_OPTS=-Xms64m -Xmx512m -Xss256k -XX:+UseG1GC
    Volume=/var/lib/ani-rss:/config
    Volume=/storage:/storage

    [Service]
    Restart=always
    TimeoutStartSec=300

    [Install]
    WantedBy=multi-user.target
  '';
}
