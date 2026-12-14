# Blender models for Hoofin' It

How models are made here. The background (two guides, the reasoning) is in `docs/blender-notes.md`.

- **Blender:** `/Applications/Blender.app/Contents/MacOS/Blender` on the MacBook (5.2.2). On the
  Windows desktop it's `C:\Users\Liam\AppData\Local\Programs\Blender\Blender Foundation\Blender 5.3\blender.exe`
  (5.3.0, unpacked there on Dec 4 without admin rights; blender.org refuses scripted downloads, so it
  came from the official Berkeley mirror, checked against winget's checksum).
- **One folder per model** (`blender/hoof_pick/`), holding:
  - `parts.json`: every part's size in **cm**, what it's made of and what it attaches to. Liam OKs it
    before anything is built.
  - `build.py`: builds the whole model from nothing. Run it with
    `Blender -b --factory-startup --python blender/<model>/build.py`, from the project folder.
  - `preview.png`: front, side, top and three-quarter views, written by every run.
- **The output** is a `.glb` in `godot/models/`, which Godot imports directly. Modifiers are applied,
  there's one named object per part, and the origin is where the game holds the tool.
- **Real size, real units.** Build in metres from the cm in `parts.json`, with Z up. The game
  scales the model to fit.
- **Steel is the game's steel:** metallic 0.35, roughness 0.32 (like `shapes.gd`). Full metal (1.0)
  reflects the dim barn and shows up black in the game.
- **Simple shapes:** turned profiles (like a lathe) and swept tubes, with smooth shading. No
  downloaded models.
- **Budget:** keep under the triangle count in `parts.json`, with at most 3 materials.
- **References** (when there are some) go in `blender/<model>/ref/`: flat front, side and top
  pictures of the real thing, one per image, plus one size known for certain (`ref/README.md` says
  which). Compare the preview with them, not just with the numbers.
- **The loop:** after each change, render the preview, list what's off in cm, and fix it. Do at
  most 3 rounds, then show Liam.
- **The joints check, in numbers:** `build.py` prints, for every part, the gap to the part it
  attaches to (from `parts.json`'s `attaches_to`). Every gap must be 0 (touching or overlapping
  by under 1 mm), and nothing may float. Fix any gap before showing Liam.
- **A fresh critic:** after the build, a separate agent that never saw it gets `preview.png`,
  `parts.json` and the references, and returns at most 5 problems, each with a fix in numbers.
  The builder fixes what it agrees with (in at most the 3 rounds) and says what it didn't.
- **Switchable versions until Liam picks.** A new model goes in next to the one it replaces, so Liam
  can flip between them. Once he approves one, the versions no longer used are deleted (models,
  folders and code), as Liam asked on Dec 1; git's history keeps them.

## Liam's corrections

Every correction Liam gives goes here, so later models don't repeat it.

- **Hand tools share one wooden handle style** (Dec 1, from Liam's photos of real hoof and loop
  knives): warm mid-brown wood (`#9b5b34`, matte, roughness 0.7), an oval cross-section (about
  2.8 cm tall × 2.0 cm wide) that swells toward the back and ends in a rounded butt, a gentle
  banana curve along its length, **two brass rivets** (`#c8a046`, about 0.7 cm across, slightly
  domed) through the side, and the steel tang showing as a thin strip in a slot along the
  underside. Three materials: wood, the game's steel, brass. Machines (the hoof grinder, which
  replaced the power drill) only borrow the wood for their grip: straight, no rivets or tang.
  Finishing details, so all three match (from the critics, Dec 1):
  - The tang follows the handle's curve, sits 0.05 cm under the wood surface in a slot wider than
    itself (a dark gap each side), and stops 0.4 cm short of the front face. From the front you see
    only the steel going into the wood.
  - The front edge of the handle is rounded (about 0.2 cm), not a flat sawn cut.
  - The rivets have 16 sides and a low smooth dome (about 0.08 cm). The handle has at least 18
    sides around.
- **The trimming line shares red grips** (Dec 1, Liam): the nippers have red rubber-dipped grips
  on black steel (like their photos), the hoof rasp a red grip, and the electric trimmer a red and
  black body like its angle grinder photos. Each tool line has its own look: wood for the picks,
  red for trimming.
- **The shoeing line has black and gold handles** (Dec 1, Liam's idea; the exact look is settled
  in the parts lists he OKs): like `driving_hammer/ref/side_plated_handle.webp`, a flat handle with
  a black steel core showing along its edges and **gold plates on both sides** (#dcb244, metallic 0.35,
  roughness 0.25: Liam picked it on Dec 2 over the first #d4a93a, which read as mustard), held by black rivets. The hammers' heads are the game's
  steel. The power nailer is a black body with gold side panels on its grip, not a brand's colours.
  The hammer handles stay deep (2.6 cm swelling to 3.0), deeper than a real one: Liam compared a
  slim 1.8-to-2.1 version on Dec 2 and kept the deep one, so critics shouldn't suggest slimming it.
  So the lines are wood (picks), red (trimming) and gold (shoeing).
- **The hoof grinder is held turned over** (Dec 1): a half turn about its handle, so the steel head
  sits on top of the disc and the gold shows as a ring around it.
- **Tools in hand show their working end side-on**, so its shape reads from the camera. The starter
  pick's hook opens down and to the left (Dec 1). A real pick's hook would dig straight into the hoof,
  but that hides it.
- **Every tool is held in the same pose** (Dec 4): Liam found them each angled their own way. All of
  them lie flat across the screen like the hammers, the handle 40 degrees below level pointing down
  and right, the side facing you, tipped back a little so the working end leans into the hoof
  (`godot/scripts/shoes/kit.gd`: `posed()`, `TOOL_ANGLE`, `TOOL_ROLL`). A new model only needs its
  working point at the origin, its handle along Blender +Y, and to say which side shows (`face`).
  "Toward you", handles coming down-right toward the camera like the old picks, was tried and dropped.
- **People stand the way people stand** (Dec 14, the farrier's legs): Liam rejected a deep squat (thighs
  flat, the knee bent about 90 degrees), and then a 37-degree crouch, as "extreme and unnatural". Keep joints
  near straight unless the photos clearly show otherwise (the legs now bend about 18 degrees at the knee).
  Two legs belong to one body: they close in toward a crotch, where a seat joins them, never two separate
  columns. And judge the size from the game's own camera, not the Blender preview: the barn camera is about
  30 cm from the hoof, so true-to-life legs filled the screen and read as "way too big". Shrinking their
  length as well showed the open tops of the thighs like boots, until the seat closed them (the thighs are
  now 20 cm, so the crotch shows at the top of the view).
