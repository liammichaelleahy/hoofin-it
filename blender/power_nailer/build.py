"""The power nailer (act 1), and the steam nailer and the twin nailer (act 2).

  Blender -b --factory-startup --python-exit-code 1 --python blender/power_nailer/build.py [-- <model name>]

Writes godot/models/power_nailer.glb, steam_nailer.glb and twin_nailer.glb. The origin is the tip of the steel nose; nails fire
along -Y, the grip hangs down -Z, and +X faces you, so you see its pistol outline. No brand's name or colours:
a black body with gold plates on the grip (Liam).
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import paint as P
import handtools as H


def side(name, outline, thick, mat, bevel=0.4, x=0.0):
    """A block cut to an outline in the side view (y, z), thick across"""
    return P.prism(name, outline, thick, mat, at=(x, 0, 0), bevel=bevel)


def grip(top=-2.0, plate="gold", core="black", pin="black"):
    c = side("grip", [(14.0, top), (19.8, top), (20.6, -11.4), (16.7, -11.4), (16.2, -7.5)], 3.0, P.paint(core, size=1.6, base=0.52, light=0.36, edge=0.7), 0.5)
    pl = [side("p", [(15.3, top - 1.0), (18.8, top - 1.0), (19.5, -10.2), (17.5, -10.2), (17.0, -7.4)], 0.6, P.paint(plate, size=1.2, base=0.52, light=0.3), 0.2, s * 1.7) for s in (-1, 1)]
    pins = [H.rivet("r", (0, y, z), 1.98, 0.5, pin, base=0.3) for y, z in ((17.0, -4.4), (18.3, -8.8))]
    return [c, P.join("grip_plates", pl), P.join("grip_rivets", pins)]


def nose(ramp, z=0.0, name="nose"):
    r = lambda y, a, b: P.ring((0, y, z), (0, 1, 0), a, b, 8, power=5)
    return P.loft(name, [r(0, 0.55, 0.55), r(0.35, 0.8, 0.8), r(2.2, 0.85, 0.85), r(2.5, 1.35, 1.45), r(5.0, 1.45, 1.6)], P.paint(ramp, size=0.9, base=0.5, light=0.38))


def power_nailer():
    black = lambda b=0.52, s=1.8: P.paint("black", size=s, base=b, light=0.4, edge=0.8)
    obs = [nose("steel")]
    obs.append(side("housing", [(3.8, -2.4), (17.6, -2.4), (20.6, -1.2), (21.4, 1.2), (20.0, 3.8), (6.2, 3.8), (3.8, 2.4)], 5.4, black(0.5, 2.2), 0.85))
    obs.append(side("housing_stripes", [(6.6, 0.6), (19.6, 0.6), (18.9, 2.0), (7.6, 2.0)], 5.75, P.paint("gold", size=1.2, base=0.54, light=0.26), 0.15))
    obs.append(side("magazine", [(3.7, -1.5), (7.3, -1.5), (8.6, -13.4), (4.6, -13.4)], 2.8, black(0.42), 0.35))
    obs.append(side("magazine_rail", [(3.0, -1.6), (4.5, -1.6), (5.6, -12.7), (4.1, -12.7)], 3.3, P.paint("steel", size=0.9, base=0.46, light=0.36), 0.25))
    obs += grip()
    obs.append(side("trigger", [(12.2, -2.0), (13.9, -2.0), (13.5, -3.9), (13.9, -5.4), (12.9, -5.2), (12.2, -3.8)], 1.1, P.paint("steel", size=0.7, base=0.5), 0.2))
    obs.append(side("frame", [(4.4, -11.9), (20.9, -10.7), (20.9, -12.9), (4.6, -13.9)], 3.5, black(0.5), 0.4))
    obs.append(side("battery", [(10.2, -12.8), (22.0, -12.5), (22.4, -16.6), (10.6, -16.9)], 5.4, black(0.46), 0.6))
    obs.append(side("battery_stripe", [(10.0, -14.0), (22.4, -13.8), (22.5, -14.8), (10.1, -15.0)], 5.7, P.paint("gold", size=0.9, base=0.52, light=0.26), 0.12))
    obs.append(P.join("lights", [P.box("l", (0.3, 0.75, 0.6), P.paint("green", base=0.85, size=0.4), at=(s * 2.72, 12.6 + 1.3 * k, -15.8), bevel=0.08) for k in range(3) for s in (-1, 1)]))
    # the driver's steel cap, bolted on the back
    obs.append(P.lathe("cap", [(20.4, 1.5), (21.6, 1.6), (22.0, 1.1)], P.paint("steel", size=0.9), sides=8, centre=(0, 0, 0.9)))
    H.done(obs, "power_nailer", H.LIGHT_X, [("nose", "housing"), ("housing_stripes", "housing"), ("magazine", "housing"), ("magazine_rail", "magazine"), ("grip", "housing"), ("grip_plates", "grip"),
           ("grip_rivets", "grip_plates"), ("trigger", "housing"), ("frame", "grip"), ("frame", "magazine"), ("battery", "frame"), ("battery_stripe", "battery"), ("lights", "battery"), ("cap", "housing")], note="act 1", folder=HERE)


def steam_nailer():
    """One barrel, with a little riveted copper boiler standing on top, a brass chimney and a pipe down to the
    barrel: between the sledge and the twin nailer (Liam, Dec 26)"""
    iron = lambda b=0.5, s=1.8: P.paint("iron", size=s, base=b, light=0.4, edge=0.8)
    obs = [nose("steel")]
    obs.append(side("housing", [(4.2, -2.2), (16.8, -2.2), (19.4, -0.8), (19.6, 1.8), (18.2, 3.2), (5.4, 3.2), (4.2, 2.0)], 4.8, iron(0.48, 2.2), 0.7))
    obs.append(P.join("bands", [side("b", [(y, -2.4), (y + 0.9, -2.4), (y + 0.9, 3.45), (y, 3.45)], 5.2, P.paint("brass", size=1.0, base=0.5), 0.25) for y in (5.4, 16.0)]))
    obs.append(P.lathe("boiler", [(7.0, 1.2), (7.4, 2.4), (8.4, 2.9), (15.0, 2.9), (16.0, 2.4), (16.4, 1.2)], P.paint("copper", size=2.0, base=0.44, light=0.38), sides=8, centre=(0, 0, 5.2)))
    obs.append(P.join("boiler_bands", [P.lathe("b", [(y, 2.8), (y + 0.1, 3.2), (y + 0.8, 3.2), (y + 0.9, 2.8)], P.paint("brass", size=1.0, base=0.5), sides=8, centre=(0, 0, 5.2)) for y in (8.6, 13.9)]))
    obs.append(P.lathe("chimney", [(7.4, 1.0), (9.6, 1.0), (10.0, 1.5), (10.9, 1.7), (11.2, 1.3)], P.paint("brass", size=0.9, base=0.5), sides=8, axis="Z", centre=(0, 13.0, 0)))
    obs.append(side("pipe", [(4.6, 1.6), (5.9, 1.6), (5.9, 4.4), (7.8, 4.4), (7.8, 5.8), (4.6, 5.8)], 1.3, P.paint("copper", size=0.8, base=0.52), 0.3))
    obs += grip(plate="gold", core="black", pin="iron")
    obs.append(side("trigger", [(12.0, -1.8), (13.8, -1.8), (13.4, -3.9), (13.9, -5.4), (12.8, -5.2), (12.0, -3.8)], 1.1, P.paint("brass", size=0.7, base=0.5), 0.2))
    obs.append(side("magazine", [(4.4, -1.6), (7.6, -1.6), (9.0, -12.4), (5.6, -12.4)], 2.9, iron(0.42), 0.35))
    obs.append(side("magazine_rail", [(3.7, -1.7), (5.0, -1.7), (6.4, -11.8), (5.1, -11.8)], 1.6, P.paint("steel", size=0.8, base=0.46, light=0.36), 0.2))
    obs.append(side("frame", [(5.4, -10.9), (21.0, -10.9), (21.0, -12.9), (5.7, -12.9)], 3.7, iron(0.5), 0.45))
    H.done(obs, "steam_nailer", H.LIGHT_X, [("nose", "housing"), ("bands", "housing"), ("boiler", "housing"), ("boiler_bands", "boiler"), ("chimney", "boiler"), ("pipe", "housing"), ("pipe", "boiler"), ("grip", "housing"), ("grip_plates", "grip"),
           ("grip_rivets", "grip_plates"), ("trigger", "housing"), ("magazine", "housing"), ("magazine_rail", "magazine"), ("frame", "grip"), ("frame", "magazine")], note="act 2", folder=HERE)


def twin_nailer():
    """Two barrels, one over the other, driven by a copper air tank: brass fittings on black iron"""
    iron = lambda b=0.5, s=1.8: P.paint("iron", size=s, base=b, light=0.4, edge=0.8)
    obs = [nose("steel"), nose("steel", 3.5, "nose_2")]
    obs.append(side("housing", [(4.4, -2.0), (15.6, -2.0), (17.4, -0.6), (17.4, 4.4), (15.8, 5.6), (5.4, 5.6), (4.4, 4.6)], 4.8, iron(0.46, 2.2), 0.7))
    obs.append(P.join("bands", [side("b", [(y, -2.2), (y + 1.0, -2.2), (y + 1.0, 5.8), (y, 5.8)], 5.2, P.paint("gold", size=1.0, base=0.5), 0.3) for y in (5.2, 14.4)]))
    obs.append(P.lathe("tank", [(17.0, 1.6), (17.6, 2.9), (18.6, 3.3), (23.0, 3.3), (24.2, 2.7), (24.7, 1.4)], P.paint("copper", size=2.0, base=0.44, light=0.38), sides=8, centre=(0, 0, 1.9)))
    obs.append(P.lathe("tank_band", [(20.0, 3.2), (20.1, 3.6), (21.0, 3.6), (21.1, 3.2)], P.paint("gold", size=1.0, base=0.5), sides=8, centre=(0, 0, 1.9)))
    dial = [P.lathe("d", [(-2.95, 1.7), (-2.8, 1.95), (2.8, 1.95), (2.95, 1.7)], P.paint("gold", size=0.9, base=0.52), sides=10, axis="X", centre=(0, 9.9, 1.8)),
            P.lathe("d", [(-3.05, 1.4), (3.05, 1.4)], P.paint("cream", size=0.9, base=0.66), sides=10, axis="X", centre=(0, 9.9, 1.8))]
    dial += [P.box("d", (0.16, 0.35, 1.7), P.paint("red", base=0.5), at=(s * 3.1, 10.1, 2.1), rot=(-35, 0, 0)) for s in (-1, 1)]
    obs.append(P.join("dial", dial))
    obs += grip(plate="gold", core="black", pin="iron")
    obs.append(side("trigger", [(12.0, -1.6), (13.8, -1.6), (13.4, -3.9), (13.9, -5.4), (12.8, -5.2), (12.0, -3.8)], 1.1, P.paint("brass", size=0.7, base=0.5), 0.2))
    obs.append(side("magazine", [(4.6, -1.5), (8.0, -1.5), (9.6, -12.4), (5.9, -12.4)], 3.6, iron(0.4), 0.35))
    obs.append(P.join("magazine_rail", [side("m", [(3.9, -1.8), (5.2, -1.8), (6.7, -11.8), (5.4, -11.8)], 0.9, P.paint("steel", size=0.8, base=0.46, light=0.36), 0.2, x) for x in (-1.6, 1.6)]))
    obs.append(side("frame", [(5.6, -10.9), (21.3, -10.9), (21.3, -13.0), (5.9, -13.0)], 4.0, iron(0.5), 0.45))
    obs.append(P.lathe("foot", [(20.4, 1.0), (21.9, 1.0), (22.2, 0.7), (23.6, 0.7), (23.8, 1.0), (24.4, 0.9)], P.paint("brass", size=0.7, base=0.5), sides=6, centre=(0, 0, -11.9)))
    H.done(obs, "twin_nailer", H.LIGHT_X, [("nose", "housing"), ("nose_2", "housing"), ("bands", "housing"), ("tank", "housing"), ("tank_band", "tank"), ("dial", "housing"), ("grip", "housing"), ("grip_plates", "grip"),
           ("grip_rivets", "grip_plates"), ("trigger", "housing"), ("magazine", "housing"), ("magazine_rail", "magazine"), ("frame", "grip"), ("frame", "magazine"), ("foot", "frame")], note="act 2", folder=HERE)


for name in H.wanted(["power_nailer", "steam_nailer", "twin_nailer"]):
    P.reset()
    globals()[name]()
