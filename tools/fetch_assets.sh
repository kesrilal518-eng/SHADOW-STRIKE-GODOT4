#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MODELS="$ROOT/assets/models"
HDR="$ROOT/assets/hdr"
mkdir -p "$MODELS" "$HDR"
download() {
  local url="$1" out="$2"
  if [[ -f "$out" && -s "$out" ]]; then
    echo "OK exists: $out"
    return 0
  fi
  echo "Downloading $out ..."
  curl -L --fail --retry 3 -o "$out" "$url"
}
download "https://vinish-models.pages.dev/soldiers/infantry-soldier.glb" "$MODELS/infantry_soldier.glb"
download "https://vinish-models.pages.dev/military-trucks-and-4x4s/light-utility-4x4.glb" "$MODELS/light_utility_4x4.glb"
download "https://vinish-models.pages.dev/factories-and-warehouses/brick-factory.glb" "$MODELS/brick_factory.glb"
download "https://vinish-models.pages.dev/abandoned-buildings/boarded-up-house.glb" "$MODELS/boarded_house.glb"
echo "Assets ready."
ls -lh "$MODELS"
