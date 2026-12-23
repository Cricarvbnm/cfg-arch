{ config, ... }:
let
  uid = toString config.users.users.media.uid;
  gid = toString config.users.groups.media.gid;
in
{
  systemd.tmpfiles.rules = [
    "d /var/lib/peerbanhelper 0775 media media -"
  ];

  environment.etc."containers/systemd/peerbanhelper.container".text = ''
    [Unit]
    Description=PeerBanHelper Anti-Leech Service (Podman)
    After=network-online.target qbittorrent.service
    Wants=network-online.target

    [Container]
    Image=docker.io/ghostchu/peerbanhelper:latest
    ContainerName=peerbanhelper
    Network=host
    User=${uid}:${gid}
    Environment=TZ=Asia/Shanghai
    Volume=/var/lib/peerbanhelper:/app/data

    [Service]
    Restart=always
    TimeoutStartSec=300
    TimeoutStopSec=30

    [Install]
    WantedBy=multi-user.target
  '';
}
