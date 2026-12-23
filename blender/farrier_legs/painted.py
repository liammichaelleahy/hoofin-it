"""The farrier's legs (build.py's shapes, sizes and pose, as Liam corrected them) in the painted-pixel style.
    LEGS_SIZE=0.45 Blender -b --factory-startup --python blender/farrier_legs/painted.py
Writes godot/models/farrier_legs_painted.glb. build.py still makes the older, unpainted one."""
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib")); sys.path.insert(0, HERE)
import paint as P  # noqa: E402
import build as B  # noqa: E402

parts = B.parts
S = B.SIZE * 6
mats = {
    "apron": P.paint("leather", ramp_colors=["#1d1318", "#35231f", "#523729", "#735036", "#99744c", "#c4a274"], size=S, grain=0.32, edge=0.6, crease=0.7, light=0.34, base=0.42),
    "knee_pad": P.paint("leather", size=S, grain=0.3, edge=0.4, base=0.48),
    "knife_pocket": P.paint("leather", size=S, grain=0.3, edge=0.4, base=0.52),
    "stitching": P.paint("cream", size=0.5, base=0.62),
    "thigh_strap": P.paint("black", size=1.5, base=0.5, edge=0.5),
    "jeans": P.paint("denim", size=S, grain=0.34, light=0.34),
    "seat": P.paint("denim", size=S * 1.5, grain=0.34, light=0.3),
    "buckle": P.paint("brass", size=0.8),
}
for o in parts:
    o.data.materials.clear(); o.data.materials.append(mats[o.name[:-2]])
    if o.data.color_attributes:
        o.data.color_attributes.remove(o.data.color_attributes[0])
bpy.context.view_layer.update()
P.report(parts)
m = P.paint_group(parts, "farrier_legs", 1024, (0.35, -0.6, 0.75), samples=12)
P.use_paint(parts, m)
for o in bpy.data.objects:
    if o.type == "EMPTY":
        o["export"] = True
P.export(parts, "farrier_legs_painted")
