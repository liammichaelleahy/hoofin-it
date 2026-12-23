#!/bin/zsh
# view.sh <project root> <glb> <out.png> [per_cm=5 zoom=1 tint=#hex]: a model sheet with the game's shader (stops on error, or after 25 s)
R=$1; F=$2; O=$3; shift 3; L=$(mktemp -t hoofview); t0=$SECONDS
/Applications/Godot.app/Contents/MacOS/Godot --path $R/godot --resolution 320x200 res://scenes/viewer.tscn -- file=$F out=$O "$@" > $L 2>&1 & P=$!
while kill -0 $P 2>/dev/null; do sleep 0.3
  if grep -qE 'SCRIPT ERROR|SHADER ERROR|Parse Error' $L; then sleep 1; kill $P 2>/dev/null; break; fi
  (( SECONDS - t0 > 25 )) && { kill $P 2>/dev/null; echo "view TIMED OUT"; break; }
done; wait $P 2>/dev/null; grep -E -A3 "ERROR|VIEW" $L | head -${LINES_MAX:-24}; rm -f $L; echo "$((SECONDS-t0))s"
