#!/bin/sh
# Makes the label catalog the app ships (ARCHITECTURE §4.7) from Data/UVVAWines.json, checked by pack_content.py.
# Run it after pack_content.py, every time the wines in Data/ change.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SEED="$(mktemp -d)/seed.json"
python3 "$ROOT/Scripts/pack_content.py" --seed "$SEED"
swift run -c release --package-path "$ROOT/Robot" label-pack \
    --seed "$SEED" --out "$ROOT/Packages/Core/Sources/CoreUI/Resources/LabelCatalogPack.zlib"
