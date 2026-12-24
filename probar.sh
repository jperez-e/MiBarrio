#!/usr/bin/env bash
# Ejecuta todas las pruebas automáticas. Uso: ./probar.sh
cd "$(dirname "$0")"
G=toolchain/godot/Godot_v4.7.2-stable_win64_console.exe
"$G" --headless --path game --import >/dev/null 2>&1
r=0
for t in compile tests e2e; do
  echo "== $t"; "$G" --headless --path game --resolution 1280x720 res://tests/$t.tscn > $t.log 2>&1 || r=1
  grep -E "FALLO|NO COMPILA|SCRIPT ERROR|RESULTADO|scripts=" $t.log
  grep -q "SCRIPT ERROR" $t.log && r=1
done
[ $r = 0 ] && echo "TODO CORRECTO" || echo "HAY FALLOS"; exit $r
