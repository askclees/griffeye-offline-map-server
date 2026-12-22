#!/usr/bin/env bash
# Collect everything the offline machine needs in dist/offline-maps/
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
[ -f data/map.mbtiles ] || { echo "No map found. Run ./build.sh <region> first." >&2; exit 1; }
OUT=dist/offline-maps; rm -rf "$OUT"; mkdir -p "$OUT/data"
docker compose -f server/docker-compose.yml pull -q
docker save -o "$OUT/images.tar" $(docker compose -f server/docker-compose.yml config --images)
cp -r server start.sh README.md "$OUT/"
cp data/map.mbtiles "$OUT/data/"; cp data/map.info.txt "$OUT/data/" 2>/dev/null || true
(cd "$OUT" && find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS)
du -sh "$OUT"
