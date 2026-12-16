#!/bin/sh
# Packs extension/ into ViolinFingerboard.mext (a zip with manifest.json at its root).
set -e
cd "$(dirname "$0")/extension"
rm -f ../ViolinFingerboard.mext
zip -q -X -D -r ../ViolinFingerboard.mext .
echo "ViolinFingerboard.mext"
