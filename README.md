# opensim-dotnet

[![Build and Push Docker Image](https://github.com/firstof9/opensim-dotnet/actions/workflows/docker-build-push.yml/badge.svg)](https://github.com/firstof9/opensim-dotnet/actions/workflows/docker-build-push.yml)

Docker container configurations for running [OpenSim](https://github.com/opensim/opensim) (Simulator and Robust grid services) on the modern **.NET 8.0 runtime**.

Images are automatically built and published to the GitHub Container Registry (GHCR):
- **Robust Grid Services**: `ghcr.io/firstof9/robust:latest`
- **OpenSim Simulator**: `ghcr.io/firstof9/sim:latest`

---

## Directory Structure

```text
opensim-dotnet/
├── .github/workflows/
│   └── docker-build-push.yml  # GitHub Actions automated build/push pipeline
├── examples/
│   ├── grid/                  # Starter .ini configs for standard Grid mode
│   ├── hypergrid/             # Starter .ini configs for Hypergrid (HG) mode
│   ├── standalone/            # Starter .ini configs + compose for Standalone mode
│   └── standalone-hypergrid/  # Starter .ini configs for Standalone Hypergrid mode
├── robust/
│   ├── Dockerfile             # Docker recipe for Robust Grid Services
│   └── Robust.exe.config      # Default log4net config for Robust
├── sims/
│   ├── Dockerfile             # Docker recipe for the Simulator
│   └── OpenSim.exe.config     # Default log4net config for OpenSim
├── docker-compose.yml         # Docker Compose orchestration
├── .gitignore
├── LICENSE
└── README.md
```

---

## Getting Started: Host Setup

Before starting the containers, pre-create the host directories and configuration file placeholders. If you do not create them first, Docker Compose will create them automatically as directories owned by `root`, resulting in permission errors.

### Standard Linux Setup
Run the following commands in the root of your project directory:

```bash
# Create directories for persistent simulator data and assets
mkdir -p persistence fsassets

# Copy starter configuration files (choose either `examples/grid` or `examples/hypergrid`)
cp -r examples/hypergrid ./config
```

Then edit the files in `./config/` to set your hostname (`YOUR_GRID_HOST`) and database credentials (`YOUR_DB_PASSWORD`).

### UGreen NAS (UGOS / UGOS Pro) Setup
If you are deploying on a UGreen NAS:
1. **Directory Location:** The persistent directories should be created inside your shared `docker` folder, typically located at `/volume1/docker/` (e.g., `/volume1/docker/opensim-dotnet/`).
2. **Setup via SSH:**
   Connect to your NAS via SSH, navigate to your docker directory, and create the folders:
   ```bash
   cd /volume1/docker/
   mkdir -p opensim-dotnet/config opensim-dotnet/persistence opensim-dotnet/fsassets
   ```
   Copy the starter `.ini` files from `examples/grid/` or `examples/hypergrid/` into `/volume1/docker/opensim-dotnet/config/` and update `YOUR_GRID_HOST` and `YOUR_DB_PASSWORD`.
3. **Setup via File Manager:**
   If you prefer using the File Manager GUI:
   - Open **File Manager** and navigate to your `docker` shared folder.
   - Create a folder named `opensim-dotnet`.
   - Inside `opensim-dotnet`, create three folders: `config`, `persistence`, and `fsassets`.
   - Upload the four starter `.ini` files (`Robust.ini`, `OpenSim.ini`, `Regions.ini`, `GridCommon.ini`) from `examples/grid/` or `examples/hypergrid/` into the `config/` folder after editing `YOUR_GRID_HOST` and `YOUR_DB_PASSWORD`. If the files are missing before deployment, Docker will create them as directories, causing startup failures.

---

## Configuration & Volumes

Tailor the following mounted files and directories to your grid layout:

### 1. Configuration Files (in `./config/`)
- **`Robust.ini`**: Main configuration for Robust grid services.
- **`OpenSim.ini`**: Main simulator configuration.
- **`Regions.ini`**: Definitions of simulator regions.
- **`GridCommon.ini`**: Shared configuration (database connection strings, service URLs) included by both OpenSim and Robust.

### 2. Persistent Storage Directories
- **`./fsassets/`**: Mapped directory where Robust stores binary asset data.
- **`./persistence/`**: Mapped directory for simulator state and local databases (if using SQLite).
- **`./imports/`** *(Optional)*: Commented out in `docker-compose.yml`; uncomment to import/export OAR/IAR files from/to the host.

---

## Orchestration (Docker Compose)

### Standard Docker Compose
Spin up both services with the provided `docker-compose.yml` file:

```yaml
services:
  robust:
    image: ghcr.io/firstof9/robust:latest
    container_name: robust-server
    restart: unless-stopped
    stdin_open: true
    tty: true
    ports:
      - "8002:8002/tcp"
      - "8003:8003/tcp"
    environment:
      - PUID=1000 # Match your host/NAS user's UID (run `id` to check)
      - PGID=1000 # Match your host/NAS user's GID (run `id` to check)
      - TZ=UTC # Replace with your local timezone, e.g., America/Phoenix
      # DOTNET_GCConserveMemory specifies the Garbage Collector memory conservation level (1-9, where 9 is most aggressive).
      - DOTNET_GCConserveMemory=4
      # DOTNET_GCHighMemPercent specifies the GC memory limit high threshold percent in hexadecimal (0x4B = 75 in decimal).
      - DOTNET_GCHighMemPercent=4B
    volumes:
      - ./config/Robust.ini:/home/opensim/opensim/bin/Robust.ini:ro
      - ./config/GridCommon.ini:/home/opensim/opensim/bin/config-include/GridCommon.ini:ro
      - ./fsassets:/home/opensim/opensim/bin/fsassets

  sim:
    image: ghcr.io/firstof9/sim:latest
    container_name: sim-server
    restart: unless-stopped
    stdin_open: true
    tty: true
    ports:
      - "9000:9000/tcp"
      - "9000-9005:9000-9005/udp"
    environment:
      - PUID=1000 # Match your host/NAS user's UID (run `id` to check)
      - PGID=1000 # Match your host/NAS user's GID (run `id` to check)
      - TZ=UTC # Replace with your local timezone, e.g., America/Phoenix
      # DOTNET_GCConserveMemory specifies the Garbage Collector memory conservation level (1-9, where 9 is most aggressive).
      - DOTNET_GCConserveMemory=4
      # DOTNET_GCHighMemPercent specifies the GC memory limit high threshold percent in hexadecimal (0x4B = 75 in decimal).
      - DOTNET_GCHighMemPercent=4B
    volumes:
      - ./config/Regions.ini:/home/opensim/opensim/bin/Regions/Regions.ini:ro
      - ./config/OpenSim.ini:/home/opensim/opensim/bin/OpenSim.ini:ro
      - ./config/GridCommon.ini:/home/opensim/opensim/bin/config-include/GridCommon.ini:ro
      - ./persistence:/home/opensim/opensim/bin/persistence
      # - ./imports:/home/opensim/opensim/bin/imports
```

### UGreen NAS Docker Compose
For deployments using the UGreen NAS Container Manager interface or SSH, relative volume paths (e.g., `./config/`) may not resolve correctly or can cause permission/startup errors. Use absolute paths pointing to your shared `docker` folder on the NAS (typically `/volume1/docker/opensim-dotnet/`).

> [!NOTE]
> Set `PUID` and `PGID` to match your NAS user's UID and GID (run `id` via SSH to check, e.g. `1002` and `10`). On startup, `entrypoint.sh` remaps the container's `opensim` user to that UID/GID and fixes ownership automatically—do **not** use Docker's `user:` directive.

Here is the tailored `docker-compose.yml` for UGreen NAS:

```yaml
services:
  robust:
    image: ghcr.io/firstof9/robust:latest
    container_name: robust-server
    restart: unless-stopped
    stdin_open: true
    tty: true
    ports:
      - "8002:8002/tcp"
      - "8003:8003/tcp"
    environment:
      - PUID=1000 # Match your host/NAS user's UID (run `id` to check)
      - PGID=1000 # Match your host/NAS user's GID (run `id` to check)
      - TZ=UTC # Replace with your local timezone, e.g., America/Phoenix
      # DOTNET_GCConserveMemory specifies the Garbage Collector memory conservation level (1-9, where 9 is most aggressive).
      - DOTNET_GCConserveMemory=4
      # DOTNET_GCHighMemPercent specifies the GC memory limit high threshold percent in hexadecimal (0x4B = 75 in decimal).
      - DOTNET_GCHighMemPercent=4B
    volumes:
      - /volume1/docker/opensim-dotnet/config/Robust.ini:/home/opensim/opensim/bin/Robust.ini:ro
      - /volume1/docker/opensim-dotnet/config/GridCommon.ini:/home/opensim/opensim/bin/config-include/GridCommon.ini:ro
      - /volume1/docker/opensim-dotnet/fsassets:/home/opensim/opensim/bin/fsassets

  sim:
    image: ghcr.io/firstof9/sim:latest
    container_name: sim-server
    restart: unless-stopped
    stdin_open: true
    tty: true
    ports:
      - "9000:9000/tcp"
      - "9000-9005:9000-9005/udp"
    environment:
      - PUID=1000 # Match your host/NAS user's UID (run `id` to check)
      - PGID=1000 # Match your host/NAS user's GID (run `id` to check)
      - TZ=UTC # Replace with your local timezone, e.g., America/Phoenix
      # DOTNET_GCConserveMemory specifies the Garbage Collector memory conservation level (1-9, where 9 is most aggressive).
      - DOTNET_GCConserveMemory=4
      # DOTNET_GCHighMemPercent specifies the GC memory limit high threshold percent in hexadecimal (0x4B = 75 in decimal).
      - DOTNET_GCHighMemPercent=4B
    volumes:
      - /volume1/docker/opensim-dotnet/config/Regions.ini:/home/opensim/opensim/bin/Regions/Regions.ini:ro
      - /volume1/docker/opensim-dotnet/config/OpenSim.ini:/home/opensim/opensim/bin/OpenSim.ini:ro
      - /volume1/docker/opensim-dotnet/config/GridCommon.ini:/home/opensim/opensim/bin/config-include/GridCommon.ini:ro
      - /volume1/docker/opensim-dotnet/persistence:/home/opensim/opensim/bin/persistence
      # - /volume1/docker/opensim-dotnet/imports:/home/opensim/opensim/bin/imports
```

Run the stack in the background:
```bash
docker compose up -d
```

### Environment Parameters (.NET Tuning)
The compose file includes .NET Garbage Collector settings configured to optimize resource utilization:
- `DOTNET_GCConserveMemory=4`: Aggressively conserves memory usage (GC aggressiveness level 4).
- `DOTNET_GCHighMemPercent=4B`: Restricts the GC high memory threshold to 75% (`4B` in hexadecimal) of host memory limits to prevent container OOM termination.
- `TZ`: Defines the container timezone, aligning timestamps inside logs.

---

## Interactive Console Administration

Since both services run in background detached mode, direct access to the command-line interfaces requires attaching to their interactive Docker TTYs.

### Attaching to the Console
To attach to the simulator console or Robust grid services console:
```bash
docker attach sim-server
# OR
docker attach robust-server
```

### Safely Detaching
> [!WARNING]
> Do NOT use `Ctrl + C` to exit the attached console; doing so will send a kill signal and terminate the entire OpenSim/Robust server.
>
> To safely detach and leave the server running in the background, press:
> **`Ctrl + P`**, followed by **`Ctrl + Q`**.

---

## Advanced Configuration: Remote Console

For a more robust and secure administration method, you can set up OpenSim's built-in remote console (Telnet-based server) which allows you to log in without attaching to the container's standard input.

1. In your `OpenSim.ini` (or `Robust.ini`), configure the `[Network]` section:
   ```ini
   [Network]
     ConsoleUser = "admin"
     ConsolePass = "securepass123"
     ConsolePort = 9000
   ```
2. Set `Console = "Connector"` in the `[Startup]` section of the config.
3. Access the console via any standard Telnet or SSH client pointing to the respective container port.

---

## Database Setup (SQLite vs. MariaDB/MySQL)

By default, standalone OpenSim instances utilize SQLite, storing database files inside the `./persistence/` directory.

- **For production, multi-region, or grid deployments**, it is highly recommended to migrate/configure OpenSim and Robust to connect to an external **MariaDB/MySQL** database.
- You can configure the database connection string in `GridCommon.ini` under the database settings:
  ```ini
  [DatabaseService]
      StorageProvider = "OpenSim.Data.MySQL.dll"
      ConnectionString = "Data Source=db_host;Database=opensim;User ID=opensim;Password=secure_password;"
  ```
- If desired, you can add a database service (such as `mariadb:10.11`) directly to your `docker-compose.yml` to keep the database container managed within the same stack.

---

## CI/CD Pipeline

The GitHub Actions workflow (`.github/workflows/docker-build-push.yml`) builds both
images and publishes them to the GitHub Container Registry (`ghcr.io/firstof9/sim`
and `ghcr.io/firstof9/robust`).

1. **On every push to `main`** (and on manual `workflow_dispatch`) the images are
   rebuilt and pushed.
2. **Daily cron at 04:00 UTC** polls the upstream OpenSim repository for a new
   release. The build only pushes when the upstream release differs from what is
   already published to GHCR (compared via the image's OCI `version` label, read
   back with `skopeo`), so you get a fresh image on a new release without daily
   rebuild spam.

### How the image is built

Both Dockerfiles use BuildKit and resolve the OpenSim build **at build time** from
the upstream GitHub release instead of hard-coding a download URL:

- `FROM mcr.microsoft.com/dotnet/runtime:8.0` (runtime-only base image).
- Queries `https://api.github.com/repos/opensim/opensim/releases/latest`, finds the
  `LastDotNetBuild.zip` asset with `jq`, downloads it, and unzips it.
- Downloads run as a **non-root** `opensim` system user.
- The image carries **OCI traceability labels** (`org.opencontainers.image.version`,
  `.source`, and `com.firstof9.opensim.release-asset-url`).

### Build arguments & secrets

Pass these to `docker build` (or via the workflow's `build-args`) to control the
build:

| Argument              | Default            | Purpose                                                        |
| --------------------- | ------------------ | -------------------------------------------------------------- |
| `SOURCE_REPO`         | `opensim/opensim`  | Repo that publishes `LastDotNetBuild.zip`.                     |
| `RELEASE_TAG`         | `unresolved`       | Stamps the OCI `version` label.                                |
| `RELEASE_ASSET_URL`   | `unresolved`       | Stamps the OCI release-asset-url label.                        |
| `EXPECTED_SHA256`     | *(empty)*          | If set, the build **fails** unless the downloaded asset matches. |

The authenticated GitHub API call uses a **BuildKit secret** (`gh_token`) so the
token is never baked into the image layers. Example local build:

```bash
docker build \
  --secret id=gh_token,env=GH_TOKEN \
  --build-arg RELEASE_TAG=v0.9.3 \
  --build-arg EXPECTED_SHA256=<sha256-of-LastDotNetBuild.zip> \
  -t ghcr.io/firstof9/sim:v0.9.3 sims/
```

> **Pinning for reproducible builds:** set `EXPECTED_SHA256` (in the workflow's
> `env:` block or as a `--build-arg`) to the known-good hash of
> `LastDotNetBuild.zip`. The build will abort on any unexpected asset change,
> protecting against a compromised upstream release.

## License

Distributed under the **MIT License**. See the `LICENSE` file for details.
