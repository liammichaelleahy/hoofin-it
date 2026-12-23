#!/bin/zsh
cd ${0:A:h} && export TITLE_WORK=${TITLE_WORK:-${TMPDIR:-/tmp}/title_scene} && ${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender} -b --factory-startup --python build.py 2>&1 | grep -E "PASS|DONE|Error|line " ; ${PYTHON:-python3} pixels.py
