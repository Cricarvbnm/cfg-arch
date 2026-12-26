{
  pkgs,
  host,
  proxyEnvPath,
}:
pkgs.writeText "ani-stack-override.yml" ''
  services:
    qbittorrent:
      volumes:
        # Mount archived/snapshotted anime library for seeding and cross-reference.
        - ${host.aniStack.archiveDir}:/archive
    jellyfin:
      env_file:
        - ${proxyEnvPath}
      devices:
        # Pass through host GPU for VA-API hardware transcoding.
        - /dev/dri:/dev/dri
''
