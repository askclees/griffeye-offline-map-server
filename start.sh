#!/usr/bin/env bash
# Start the server, or restart it with a new map. Works offline.
# Usage: ./start.sh        MAP_PORT=8080 ./start.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/server"
[ -f ../data/map.mbtiles ] || { echo "No map found. Run ./build.sh <region> first." >&2; exit 1; }
docker compose down -v   # also clears tiles cached from an older map
docker compose up -d
PORT=${MAP_PORT:-80}
for _ in $(seq 60); do
  curl -fs -o /dev/null "http://localhost:$PORT/0/0/0.png" && { echo "Map server ready: http://localhost:$PORT/"; exit 0; }
  sleep 1
done
echo "The server did not become ready. Check: docker compose -f server/docker-compose.yml logs" >&2; exit 1
