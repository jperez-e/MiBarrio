#!/usr/bin/env bash
# Regenera todo el arte (unos 20 min; las personas son lo más lento). Uso: ./generar_arte.sh [sin-personas]
set -e
cd "$(dirname "$0")"
G=toolchain/godot/Godot_v4.7.2-stable_win64_console.exe
timeout 900 "$G" --headless --path game -s res://tools/gen_art.gd
cd game/tools/arte
node vehiculos.js; node plantas.js; node suelos.js
if [ "$1" != "sin-personas" ]; then for t in cuerpo pelo retrato; do node personas.js $t; done; fi
node luz.js
cd ../../..
timeout 600 "$G" --headless --path game --import
