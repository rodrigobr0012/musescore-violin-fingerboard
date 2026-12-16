#!/bin/sh
# Builds ViolinFingerboard.mext and, when NSIS 3 is installed, the Windows installer.
# Set MAKENSIS to use another makensis command.
set -e
cd "$(dirname "$0")"
version=$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' extension/manifest.json)
rm -f ViolinFingerboard.mext ViolinFingerboard-Windows-Setup.exe
(cd extension && zip -q -X -D -r ../ViolinFingerboard.mext .)
echo ViolinFingerboard.mext
if command -v ${MAKENSIS:-makensis} >/dev/null 2>&1; then
    (cd windows && ${MAKENSIS:-makensis} -V2 -DVERSION="$version" installer.nsi)
    echo ViolinFingerboard-Windows-Setup.exe
else
    echo "NSIS not found: Windows installer skipped"
fi
