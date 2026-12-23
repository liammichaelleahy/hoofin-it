#!/bin/zsh
# build.sh [group ...]: rebuild the kitchen's models, two groups at a time (see build.py)
cd ${0:A:h}/../..
B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}
[[ $# == 0 ]] && set -- cabinets counter freezer door goods things
print -l $@ | xargs -P 2 -I{} zsh -c "ONLY={} $B -b --factory-startup --python blender/kitchen/build.py 2>&1 | grep -E 'PAINTED|TRIANGLES|Error|line '"
