# Offline map server for Magnet Griffeye

Build a street map of your country from OpenStreetMap data and serve it on a network with no internet access. It serves
standard `/{zoom}/{x}/{y}.png` tiles, so it also works with other software that accepts a custom tile URL.

This is an independent project. It is not affiliated with or supported by Magnet Forensics.

## How it works

Run the server in a small Linux virtual machine on any Windows PC or server. Prepare the VM while it has internet access,
then export it and import it on the offline network. Docker and the map are already inside, so nothing is installed offline.

If you already have a Linux machine with Docker, `curl` and `unzip`, skip to step 1.

## Prepare the VM (online)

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

## 3. Move it to the offline network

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

### Without moving a VM

If the offline side already has a Linux machine with Docker, Docker Compose and `curl`, run `./package.sh` and copy
`dist/offline-maps/` across. Then, in that folder:

```bash
sha256sum -c --quiet SHA256SUMS
docker load -i images.tar
./start.sh
```

## 4. Configure Griffeye Advanced

The setting below is confirmed working with Griffeye Advanced. It includes a `"Url"` key name, which is missing from the
OpenStreetMap example in the Admin Guide (26.8).

Back up `C:\ProgramData\Magnet Forensics\Magnet Griffeye\Data\config.json`, then add this as a top-level section:

```json
"OpenStreetMap": {
  "Url": "http://VM-ADDRESS/{1}/{2}/{3}.png"
}
```

Type `{1}/{2}/{3}` exactly as shown; Griffeye fills in the zoom and tile numbers. Separate the section from its neighbours
with a comma, then restart Griffeye and open the Map view.

To see what Griffeye requests, run `docker compose -f server/docker-compose.yml logs -f nginx`.

## Updating

Run `./build.sh` again for the newest data, then `./start.sh`, which also clears old cached tiles.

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
