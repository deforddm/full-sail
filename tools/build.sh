#!/bin/sh
# Rebuild FullSail-windows.zip. Needs Hethra.exe (Godot 4.7.2 runtime) at /tmp/hx/Hethra/Hethra.exe:
#   unzip Hethra-windows.zip from a clone of deforddm/hethra into /tmp/hx
set -e
cd "$(dirname "$0")/.."
gdparse scripts/*.gd
rm -rf /tmp/build/FullSail/FullSail.exe
mkdir -p /tmp/build/FullSail
python3 -I tools/make_windows_build.py /tmp/hx/Hethra/Hethra.exe . /tmp/build/FullSail/FullSail.exe
python3 tools/make_icon.py /tmp/build/FullSail/FullSail.ico
cp tools/README.txt /tmp/build/FullSail/README.txt
(cd /tmp/build && rm -f FullSail-windows.zip && zip -q -9 -r FullSail-windows.zip FullSail)
cp /tmp/build/FullSail-windows.zip FullSail-windows.zip
mkdir -p /mnt/project-files/full-sail/ && cp /tmp/build/FullSail-windows.zip /mnt/project-files/full-sail/FullSail-windows.zip
