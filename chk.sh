cd /c/Users/jpereze/AndroidStudioProjects/MiBarrio/game
G=../toolchain/godot/Godot_v4.7.2-stable_win64_console.exe
$G --headless --path . --import >/dev/null 2>&1
timeout 100 $G --headless --path . res://tests/compile.tscn 2>&1 | grep -E "Error:|reload|scripts=|NO COMP" | grep -vE "Could not (parse|resolve)" | awk '/Error:/{l=$0;next}{print l" | "$0;l=""}' | head -${1:-40}
