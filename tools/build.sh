#!/bin/sh
# Rebuild FullSail-windows.zip. Needs Hethra.exe (Godot 4.7.2 runtime) at /tmp/hx/Hethra/Hethra.exe:
#   unzip Hethra-windows.zip from a clone of deforddm/hethra into /tmp/hx
set -e
cd "$(dirname "$0")/.."
gdparse scripts/*.gd
python3 -I tools/check_dicts.py scripts/*.gd
# The boot script must carry the same version as the game
VER=$(sed -n 's/^const VERSION = "\(.*\)"/\1/p' scripts/main.gd)
sed -i "s/^const BASE_VERSION = \"[^\"]*\"/const BASE_VERSION = \"$VER\"/" scripts/boot.gd
mkdir -p update
rm -rf /tmp/build/FullSail/FullSail.exe
mkdir -p /tmp/build/FullSail
python3 -I tools/make_windows_build.py /tmp/hx/Hethra/Hethra.exe . /tmp/build/FullSail/FullSail.exe update/patch.pck
# The note the game reads to see if it is out of date: version, pack size, pack sha256
printf '%s\n%s\n%s\n' "$VER" "$(stat -c %s update/patch.pck)" "$(sha256sum update/patch.pck | cut -d' ' -f1)" > update/version.txt
python3 tools/make_icon.py /tmp/build/FullSail/FullSail.ico
cp tools/README.txt /tmp/build/FullSail/README.txt
(cd /tmp/build && rm -f FullSail-windows.zip && zip -q -9 -r FullSail-windows.zip FullSail)
cp /tmp/build/FullSail-windows.zip FullSail-windows.zip
mkdir -p /mnt/project-files/full-sail/ && cp /tmp/build/FullSail-windows.zip /mnt/project-files/full-sail/FullSail-windows.zip
