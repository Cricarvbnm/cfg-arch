# Host-specific settings grouped by domain.
# Only values that vary across machines belong here; service defaults stay in modules.
{
  # Shared static UID/GID for the `media` system user/group so host services
  # and container bind mounts agree on file ownership.
  media = {
    uid = 950;
    gid = 950;
  };

  storage = {
    root = "/storage";
    torrent = "/storage/torrent";
  };

  aniStack = {
    envFile = "/storage/media/ani-stack/.env";
    archiveDir = "/storage/media/video/Anime";
  };
}
