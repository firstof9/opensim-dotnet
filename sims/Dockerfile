# syntax=docker/dockerfile:1

FROM mcr.microsoft.com/dotnet/runtime:8.0

# Using Labels instead of the deprecated MAINTAINER
LABEL maintainer="firstof9 <firstof9@gmail.com>" \
      version="0.9.3" \
      description="Opensim 0.9.3 release"

# --- Build args -------------------------------------------------------------
ARG SOURCE_REPO=opensim/opensim     # repo publishing LastDotNetBuild.zip
ARG EXPECTED_SHA256=                # optional: pin expected hash; build FAILS on mismatch
ARG RELEASE_TAG="unresolved"        # --build-arg to stamp the OCI version label
ARG RELEASE_ASSET_URL="unresolved"  # --build-arg to stamp the asset-URL label
# ---------------------------------------------------------------------------

# OCI traceability labels (populate via --build-arg; a plain build leaves them
# at the "unresolved" default — LABEL can't capture a RUN-computed value).
LABEL org.opencontainers.image.title="OpenSim" \
      org.opencontainers.image.version="${RELEASE_TAG}" \
      org.opencontainers.image.source="https://github.com/opensim/opensim" \
      com.firstof9.opensim.release-asset-url="${RELEASE_ASSET_URL}"

ENV APP_HOME=/home/opensim/opensim/bin \
    DOTNET_USE_CLI_TELEMETRY=false \
    DOTNET_SYSTEM_CONSOLE_ALLOW_ANSI_COLOR_REDIRECTION=false

# Non-root user
RUN groupadd --system opensim && \
    useradd --system --gid opensim --home /home/opensim --no-create-home opensim

# Runtime deps:
#   libgdiplus  - HARD requirement for OpenSim (confirmed)
#   jq          - parse the GitHub API JSON for the latest release asset
#   wget/unzip  - fetch & extract the artifact
#   curl        - authenticated requests to the GitHub API
#   gosu        - drop root privileges to opensim (PUID/PGID) in entrypoint
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        wget unzip jq libgdiplus curl gosu \
    && rm -rf /var/lib/apt/lists/*

# Resolve the latest release, download the asset, and verify integrity.
#   GH_TOKEN        : supplied via --secret id=gh_token (see build command below)
#   EXPECTED_SHA256 : if set, build FAILS unless the downloaded hash matches
RUN --mount=type=secret,id=gh_token,required=false \
    mkdir -p "$APP_HOME/persistence" && \
    GH_TOKEN=$(cat /run/secrets/gh_token 2>/dev/null || true) && \
    RELEASE_JSON=$( { [ -n "$GH_TOKEN" ] && H="-H Authorization: Bearer ***"; }; \
                    curl -fsSL ${H:+$H} -H "User-Agent: hermes" \
                      "https://api.github.com/repos/${SOURCE_REPO}/releases/latest" ) && \
    [ -n "$RELEASE_JSON" ] || { echo "ERROR: GitHub API unreachable"; exit 1; } && \
    ASSET_URL=$(echo "$RELEASE_JSON" | jq -r '.assets[] | select(.name=="LastDotNetBuild.zip") | .browser_download_url') && \
    [ -n "$ASSET_URL" ] || { echo "ERROR: LastDotNetBuild.zip not found in latest release"; exit 1; } && \
    echo "Latest release asset: $ASSET_URL" && \
    wget -q -O /tmp/opensim.zip "$ASSET_URL" && \
    DOWNLOAD_SHA256=$(sha256sum /tmp/opensim.zip | awk '{print $1}') && \
    echo "Downloaded SHA256: $DOWNLOAD_SHA256" && \
    if [ -n "$EXPECTED_SHA256" ] && [ "$DOWNLOAD_SHA256" != "$EXPECTED_SHA256" ]; then \
        echo "ERROR: checksum mismatch (expected $EXPECTED_SHA256, got $DOWNLOAD_SHA256)"; exit 1; \
    fi && \
        unzip -o -d "$(dirname "$APP_HOME")" /tmp/opensim.zip && \
    rm -f /tmp/opensim.zip

# Copy your custom configs
COPY OpenSim.exe.config "$APP_HOME"/

# Copy entrypoint script (handles PUID/PGID remapping and drops to opensim via gosu)
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Hand ownership to the non-root user (persistence dir + logs are written here)
RUN chown -R opensim:opensim /home/opensim

WORKDIR "$APP_HOME"

ENV TERM=xterm

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

# EXEC form: dotnet is PID 1 and receives SIGTERM on docker stop
CMD ["dotnet", "OpenSim.dll", "-console=basic"]
