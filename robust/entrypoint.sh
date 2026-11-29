#!/bin/bash
set -e

# Only remap UID/GID and drop privileges if started as root.
# If a user overrides `user:` in docker-compose.yml, run the command directly.
if [ "$(id -u)" = "0" ]; then
    TARGET_UID="${PUID:-$(id -u opensim)}"
    TARGET_GID="${PGID:-$(id -g opensim)}"

    if [ "$(id -g opensim)" != "$TARGET_GID" ]; then
        # -o allows reusing an existing GID (e.g., GID 10 is 'uucp' on Debian)
        groupmod -o -g "$TARGET_GID" opensim
    fi

    if [ "$(id -u opensim)" != "$TARGET_UID" ]; then
        usermod -o -u "$TARGET_UID" -g "$TARGET_GID" opensim
    fi

    # Ensure opensim owns its home/app/data directories (ignore read-only bind mounts)
    chown -R "$TARGET_UID:$TARGET_GID" /home/opensim 2>/dev/null || true

    # Drop privileges and exec CMD as opensim (keeps dotnet as PID 1 for SIGTERM)
    exec gosu opensim "$@"
fi

exec "$@"
