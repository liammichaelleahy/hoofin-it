#!/bin/zsh
# shoot.sh <project root> <out dir> <name> <flags...>
# ENGINE="--resolution 1280x720" before it sets the window size.
# Runs one self-test with its own HOME (so its own user:// folder: safe in parallel, never touches the real save).
R=$1; O=$2; N=$3; shift 3
H=$O/$N/home; mkdir -p $H; t0=$SECONDS
HOME=$H /Applications/Godot.app/Contents/MacOS/Godot --path $R/godot ${=ENGINE} -- "$@" > $O/$N/log.txt 2>&1 &
P=$!
while kill -0 $P 2>/dev/null; do sleep 0.5
  # a crashed test never quits by itself: stop 5 s after a script error, or at the limit
  if grep -q 'SCRIPT ERROR' $O/$N/log.txt; then sleep 5; kill $P 2>/dev/null; echo "$N STOPPED: script error"; grep -A1 'SCRIPT ERROR' $O/$N/log.txt | head -4; break; fi
  if (( SECONDS - t0 > ${LIMIT:-70} )); then kill $P 2>/dev/null; echo "$N TIMED OUT"; break; fi
done; wait $P 2>/dev/null
find $H -name '*.png' -not -path '*shader_cache*' -exec mv {} $O/$N/ \; 
echo "$N: $(ls $O/$N/*.png 2>/dev/null | wc -l | tr -d ' ') pngs, $((SECONDS-t0))s, errors $(grep -c -E 'SCRIPT ERROR|ERROR' $O/$N/log.txt), user dir isolated: $([ -d "$H/Library/Application Support/Godot" ] && echo yes || echo NO)"
