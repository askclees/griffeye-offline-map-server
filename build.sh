#!/usr/bin/env bash
# Build data/map.mbtiles for one Geofabrik region. Needs internet access.
# Usage: ./build.sh europe/united-kingdom
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"; ROOT=$PWD

REGION=${1:-}; REGION=${REGION#/}; REGION=${REGION%/}
if [[ ! $REGION =~ ^[a-z0-9-]+(/[a-z0-9-]+)*$ ]]; then
  echo "Usage: $0 <region>   e.g. europe/united-kingdom, europe/france, north-america/us/vermont" >&2
  echo "Regions are the paths used on https://download.geofabrik.de/" >&2
  exit 1
fi
for c in docker curl unzip sha256sum md5sum; do
  command -v "$c" >/dev/null || { echo "Missing required command: $c" >&2; exit 1; }
done
docker info >/dev/null 2>&1 || { echo "Cannot use Docker. Is it running, and are you allowed to use it?" >&2; exit 1; }

PLANETILER=${PLANETILER_IMAGE:-ghcr.io/onthegomap/planetiler:0.11.2}
MEMORY=${MEMORY:-4g}   # Java heap, e.g. MEMORY=8g ./build.sh ...
SRC=build/sources; mkdir -p "$SRC" build/tmp data

# Fonts (about 60 MB, so not kept in the repository)
FONTS=server/tileserver/fonts
if [ ! -f "$FONTS/Noto Sans Italic/0-255.pbf" ]; then
  echo "== Downloading fonts"
  curl -fL --retry 5 -sS -o build/fonts.zip https://github.com/openmaptiles/fonts/releases/download/v2.0/noto-sans.zip
  echo "d117316544b43a5dde7ee761b36e17701e9f85574e181d76a74814240fdbaf34  build/fonts.zip" | sha256sum -c -
  mkdir -p "$FONTS"
  unzip -qo build/fonts.zip 'Noto Sans Regular/*' 'Noto Sans Bold/*' 'Noto Sans Italic/*' -d "$FONTS"
  rm build/fonts.zip
fi

# "latest" redirects to a dated file. A date already downloaded is reused.
URL=$(curl -fsSIL --retry 5 -o /dev/null -w '%{url_effective}' "https://download.geofabrik.de/$REGION-latest.osm.pbf") \
  || { echo "Region not found on Geofabrik: $REGION" >&2; exit 1; }
PBF="$SRC/$(basename "$URL")"
if [ ! -f "$PBF" ]; then
  echo "== Downloading $URL"
  curl -fL --retry 5 -C - -o "$PBF.part" "$URL"
  MD5=$(curl -fsSL --retry 5 "$URL.md5" | cut -d' ' -f1)
  echo "$MD5  $PBF.part" | md5sum -c - || { rm -f "$PBF.part"; echo "Checksum failed, run again." >&2; exit 1; }
  mv "$PBF.part" "$PBF"
fi

echo "== Building map for $REGION"
docker run --rm --user "$(id -u):$(id -g)" -e JAVA_TOOL_OPTIONS="-Xmx$MEMORY" -v "$ROOT:/work" -w /work "$PLANETILER" \
  --osm-path="$PBF" --download --download-dir="$SRC" --tmpdir=build/tmp \
  --output=data/map.new.mbtiles --force --nodemap-type=sparsearray --storage=mmap
mv data/map.new.mbtiles data/map.mbtiles
printf 'region: %s\nsource: %s\nbuilt: %s\n' "$REGION" "$URL" "$(date -u +%FT%TZ)" > data/map.info.txt
ls -lh data/map.mbtiles
echo "Done. Start the server with ./start.sh"
