# Offline map server for Magnet Griffeye

Build a street map of your country from OpenStreetMap data and serve it on a network with no internet access. It serves
standard `/{zoom}/{x}/{y}.png` tiles, so it also works with other software that accepts a custom tile URL.

This is an independent project. It is not affiliated with or supported by Magnet Forensics.

## How it works

You build the map on a computer with internet access, then move it to the offline network. There are two ways to do that:

| | Option A: Virtual machine | Option B: Docker package |
|---|---|---|
| **What you copy** | A whole VM, with Docker and the map inside | A folder with the Docker images, map and settings |
| **Offline machine needs** | VMware, VirtualBox or Hyper-V | Docker already installed (Linux or Windows) |
| **Follow** | Prepare the VM, then steps 1, 2, 3A and 4 | Prepare a Docker machine, then steps 1, 2, 3B and 4 |

## Option A: Prepare the VM (online)

1. Create a VM in VMware Workstation, VirtualBox or Hyper-V. Suggested: 4 CPUs, 8 GB memory and an 80 GB dynamic disk. Large
   countries need more; allow at least 10 times the size of the region's `.osm.pbf` download, plus 15 GB.
2. Install [Ubuntu Server](https://ubuntu.com/download/server) (64-bit Intel/AMD).
3. In the VM, install Docker and get this project:

```bash
sudo apt update && sudo apt install -y docker.io docker-compose-v2 curl unzip git
sudo usermod -aG docker $USER     # then log out and back in
git clone https://github.com/askclees/griffeye-offline-map-server.git
cd griffeye-offline-map-server
```

Members of the `docker` group effectively have root access to the VM.

## Option B: Prepare a Docker machine (online)

Allow free disk space of at least 10 times the size of your region's `.osm.pbf` download, plus 15 GB.

**Linux (Ubuntu):** use the commands in step 3 of Option A.

**Windows:** the build scripts run inside WSL2, the Linux environment built into Windows.

1. In PowerShell as administrator, run `wsl --install -d Ubuntu`, then restart if asked.
2. Install [Docker Desktop](https://www.docker.com/products/docker-desktop/). In **Settings > Resources > WSL integration**,
   turn on Ubuntu. Check Docker's licence terms, as some organisations need a paid subscription.
3. Open **Ubuntu** from the Start menu and run:

```bash
sudo apt update && sudo apt install -y curl unzip git
cd ~
git clone https://github.com/askclees/griffeye-offline-map-server.git
cd griffeye-offline-map-server
```

Keep the project in the Ubuntu home folder, as builds under `/mnt/c` are much slower. Run steps 1 and 2 in this window too.

## 1. Build the map (online)

Find your region on [Geofabrik](https://download.geofabrik.de/) and use its path:

```bash
./build.sh europe/united-kingdom
./build.sh europe/france
./build.sh north-america/us/vermont
```

Large regions may need more memory: `MEMORY=8g ./build.sh europe/france`

## 2. Start and test

```bash
./start.sh                  # port 80
MAP_PORT=8080 ./start.sh    # or another port
```

Open `http://localhost/` and enter coordinates you know. The red marker should be in the right place.

The server starts again by itself whenever the VM boots.

## 3A. Move the VM to the offline network

1. Free up space with `rm -rf build`, then shut the VM down.
2. Export it:
   - **VMware Workstation:** select the VM, then **File > Export to OVF**. Name the file `.ova` to get a single file.
   - **VirtualBox:** **File > Export Appliance** (`.ova`).
   - **Hyper-V:** right-click the VM, then **Export**.
3. Copy the export through your approved transfer process and import it on the offline host. 4 GB of memory is a
   reasonable starting point for serving maps.
4. Choose the network:
   - **Shared by several PCs:** a bridged adapter in VMware or VirtualBox (an external switch in Hyper-V) and a fixed IP address.
   - **One standalone PC:** a host-only adapter in VMware or VirtualBox (an internal switch in Hyper-V).
5. From a Griffeye PC, open `http://VM-ADDRESS/` to check it.

## 3B. Move the Docker package to the offline network

The images contain only the server software. The map is a separate file, so the package keeps them together.

### Create the package (online)

```bash
./package.sh
```

This creates `dist/offline-maps/`:

| Item | Contents |
|---|---|
| `images.tar` | The Docker images for TileServer GL and nginx |
| `data/` | Your map |
| `server/` | Settings, map style and fonts |
| `start.sh` | Start script for Linux |
| `SHA256SUMS` | Checksums, to confirm that everything copied correctly |

On Windows, run `explorer.exe dist` in the Ubuntu window to open the folder in File Explorer.

Copy the whole `offline-maps` folder through your approved transfer process. A package made on Linux works on Windows and
the other way round, but both computers need the same processor type (normally 64-bit Intel/AMD).

### Start it on offline Linux

Docker, Docker Compose and `curl` must already be installed. In the `offline-maps` folder:

```bash
sha256sum -c --quiet SHA256SUMS     # no output means every file is intact
docker load -i images.tar
bash start.sh
```

### Start it on offline Windows

Docker Desktop must already be installed, running and using Linux containers (the default). Copy the folder to a local
drive, such as `C:\offline-maps`, then in PowerShell:

```powershell
cd C:\offline-maps

# Check the files. No output means every file is intact.
Get-Content SHA256SUMS | ForEach-Object {
  $hash, $file = $_ -split '  ', 2
  if ((Get-FileHash -LiteralPath $file).Hash -ne $hash) { "FAILED: $file" }
}

docker load -i images.tar
docker compose -f server/docker-compose.yml down -v
docker compose -f server/docker-compose.yml up -d
```

Wait a few seconds, then open `http://localhost/`. If port 80 is in use, run `$env:MAP_PORT = 8080` before the `up` command
and open `http://localhost:8080/`.

- **Other PCs:** to let them connect, allow the port through Windows Firewall, in PowerShell as administrator:
  `New-NetFirewallRule -DisplayName "Offline maps" -Direction Inbound -Protocol TCP -LocalPort 80 -Action Allow`
- **After a reboot:** the server returns when Docker Desktop starts, so set Docker Desktop to start when you sign in.

## 4. Configure Griffeye Advanced

The setting below is confirmed working with Griffeye Advanced. It includes a `"Url"` key name, which is missing from the
OpenStreetMap example in the Admin Guide (26.8).

Back up `C:\ProgramData\Magnet Forensics\Magnet Griffeye\Data\config.json`, then add this as a top-level section:

```json
"OpenStreetMap": {
  "Url": "http://SERVER-ADDRESS/{1}/{2}/{3}.png"
}
```

Replace `SERVER-ADDRESS` with the address of the VM or Docker machine, or `localhost` if Griffeye runs on the same PC. 
Type `{1}/{2}/{3}` exactly as shown; Griffeye fills in the zoom and tile numbers. Separate the section from its neighbours
with a comma, then restart Griffeye and open the Map view.

To see what Griffeye requests, run `docker compose -f server/docker-compose.yml logs -f nginx`.

## Updating

Run `./build.sh` again for the newest data, then `./start.sh`, which also clears old cached tiles.

To update an offline Docker machine, run `./package.sh` again, copy the new folder across and repeat step 3B.

## Limits

- Only the region you built has detail. Other areas are mostly or completely blank.
- Street maps only: no satellite imagery, address search or reverse geocoding.
- The server uses plain HTTP and has no login. Keep it on a trusted network.

## Credits

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), available under the ODbL.
Schema and style © [OpenMapTiles](https://openmaptiles.org/); the style's licence is in
`server/tileserver/styles/bright/LICENSE.md`. Include these credits when you publish maps or screenshots.

Built with [Planetiler](https://github.com/onthegomap/planetiler),
[TileServer GL](https://github.com/maptiler/tileserver-gl) and [nginx](https://nginx.org/).

## Licence

The scripts and configuration are [MIT licensed](LICENSE). The map style and map data have their own licences, listed
under Credits.
