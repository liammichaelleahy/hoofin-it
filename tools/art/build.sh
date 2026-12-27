#!/bin/zsh
# build.sh <blender folder> <group ...>: rebuild a model set's groups, two at a time, each its own .glb
#   tools/art/build.sh kitchen goods door      tools/art/build.sh olympus temple anvil clouds
cd ${0:A:h}/../..
export SET=$1 B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; shift
one='ONLY=$1 $B -b --factory-startup --python blender/$SET/build.py 2>&1 | grep -E "^PART|PAINTED|UNWRAP|Error|line " | cut -c1-110'
print -l $@ | xargs -P 2 -n 1 zsh -c $one _
