# Hoofin' It – Blender Notes (for later)

How we plan to use Blender with Claude when the 3D art jobs come up (tool sheds in milestone 4, animal models in milestone 5). Taken from an article Liam shared on Dec 1, 2026: "How to Make 3D in Blender With Claude: Full Setup, 13 Rules and Every Prompt" by Semichenko (@semichenkko on X, Nov 25, 2026), which pulls together tips from several creators. Its view counts and claims weren't verified; the method is what's worth keeping. Nothing here is built yet.

**Blender 5.2.2 is already installed on the MacBook** at `/Applications/Blender.app/Contents/MacOS/Blender`. (Check the Windows desktop before using it there.)

## The plan in short

- **Headless scripts, not live control.** Claude writes a Python script per model step and runs Blender with no window (`Blender -b --python script.py`), then renders a PNG to look at. Every model is a script in git, so it can be rerun after any change, compared and undone, just like the game code. The article says this uses fewer tokens than the live route.
- **Live control is optional.** There is an official Blender MCP add-on (Blender Lab, needs Blender 5.1+, listed as a Claude connector) and an older community one ("MCP for Blender", with Poly Haven / Sketchfab / Hunyuan3D extras). Both use port 9876, so only run one. Useful if Liam wants to watch a model being built, or for exploring. The live add-on runs whatever code it's given with no guards: work on copies and commit first.
- **Export to Godot as glTF (`.glb`)**, which Godot imports directly. (The article exports FBX for Unity; we don't need that.)

## Which route for which model

The article's rule: **code for anything you could measure with a ruler, a generator for anything you'd have to sculpt.**

| Hoofin' It model | Route |
|---|---|
| Tools (picks, nippers, hammers, trimmers, tongs, the trident, Hephaestus pieces) | Code in Blender |
| Barn, kitchen and shop props; shoes | Code in Blender |
| Lower legs and hooves (what the barn shows) | Probably code; try it |
| Full animal bodies (unlock moment, field guide), the ending's people | A 3D generator, then cleaned up in Blender |

Everyone who built characters or animals in code got "toy robots". Generators: Tripo or Meshy (under $1 a model, needs an account: Liam's decision), or Hunyuan3D run locally (needs a strong GPU; the MacBook Air likely can't). One creator who allowed a generator found Claude only used it for about 5% of a scene and modelled the rest itself.

## The working rules

1. **A rules file for models** (`blender/CLAUDE.md` when we start). Our PS2 look as numbers, for example:
   - units in metres, origin at the base centre, a fixed forward direction
   - a triangle budget per model (pick numbers with Liam; a few hundred to ~2,000 for a tool)
   - at most 3 materials; small textures to match the game's look
   - after every change, render the same view as the reference, side by side
   - at most 3 fix rounds, then stop and show Liam
   - **every correction Liam gives goes into this file**, so later models don't repeat it (the tip the article stresses most)
2. **A reference that can be measured.** Flat orthographic views (front, side, top), one per image, white background, no perspective, no shadows. Perspective pictures make parts float, because sizes get guessed. Missing sizes are given by hand ("the handle is 4 cm wide").
3. **Numbers before shapes.** Before modelling, write a parts list (e.g. `parts.json`): each part's position, length, height, width, colour and what it attaches to. Liam OKs it first. A wrong number is a one-line fix there and a rebuild later.
4. **One part per step, then the render loop.** Build one part, render it next to the reference, list the differences in cm, fix, at most 3 rounds. Then an assembly check: the gap between every part and the part it's attached to should be 0, plus total triangles and overall size against the parts list, with renders from front, side and three-quarter views.
5. **Measure, don't eyeball.** Self-grading isn't reliable. Compare proportions as numbers against the reference (e.g. head length as a share of the whole), and how much of the outline is filled in. Fixes that worked were always a sentence with a number in it.
6. **A fresh critic** (optional). Someone who hasn't seen the build gets the render next to the reference and returns at most 5 problems, each with a fix in numbers. Could be a separate Claude session, but only if Liam wants that.

## Characters and animals from a generator

For when we do full bodies:
- Make a turnaround sheet first (front, side, back; flat; empty hands), with each view in its own slot. A view in the wrong slot gives the model a second face.
- Clean it in Blender before anything else: face it forward, feet at 0, merge duplicate points, fix normals, reduce a copy to the triangle budget and bake the colours onto it.
- Generators hand back one fused blob; split it into parts (head, body, legs) if they need to move separately.
- Bones from measured joint positions; weights by rules (e.g. a body part gets no pull from a leg bone). Check loops and foot slide in numbers.

## When it breaks (from the article)

- Parts float → the reference was in perspective.
- Running out of room on one model → one part per step.
- Toy-robot character → organic shapes built in code; use a generator.
- "Connection refused" on port 9876 → the live add-on's server isn't running, or two add-ons are fighting over the port.
- An import "times out" → check the scene before retrying; it usually finished, and a retry makes a duplicate.

## From a second guide (Dec 1)

Liam shared a second one: "How to Make Anything in 3D With Claude and Blender (Full Course)" by Rhino (@0xRhinoX on X, Nov 27, 2026). It mostly **agrees** with the first one: headless scripts, the ruler-vs-sculpt rule, flat orthographic references, a parts list in cm OK'd first, one part per step with a render loop of at most 3 rounds, and generators for characters. What it adds:

- **Anchor on one real size.** Give the model one thing whose real size is known (a horseshoe, a hoof pick in the hand) and size everything else from it. That stops parts coming out at the wrong scale.
- **A fresh session per part.** Screenshots fill up a session fast, so each part gets its own short session that starts from the rules file and the parts list.
- **Simple shapes plus modifiers.** Build from boxes, cylinders and spheres, then round and repeat them with Blender's modifiers (bevel for soft edges, mirror for left/right halves, array for rows like nail holes). No downloaded models.
- **Props as generators.** Write a prop as a function with settings and a seed (e.g. `hay_bale(width, height, messiness, seed)`), and you get many variations from one script. That fits the barn (bales, buckets, stall boards, fences). Long, thin things like tool handles and fence rails should stay in code: generators make them stubby and blurry.
- **Materials in code, lighting one change at a time.** Rough surfaces get a little roughness variation so they don't look like plastic. Change one light at a time and re-render.
- **Quick previews first.** Render previews with Blender's fast renderer (Eevee); the slow one (Cycles) only for a final picture, after Liam has OK'd the preview. For the game we mostly need the model itself, not a pretty render.
- **Export settings for Godot.** `.glb` with modifiers applied, one named object per part (so Godot can move a tool's jaw or a hammer's head separately), names kept.
- **Which Claude model:** the guide's advice is Opus for most modelling, Fable for long jobs or whole scenes, and Sonnet for simple parts and variations.
- **Live route setup**, if we ever want it: the community add-on (`ahujasid/blender-mcp`). Install its `addon.py` in Blender, add it to Claude Code with `claude mcp add blender uvx blender-mcp`, then in Blender press N, open the BlenderMCP tab and click Connect. Test it by asking for a list of what's in the scene. It needs `uv`, which this Mac doesn't have yet.

Be sceptical of: the character section. It walks through rigging (bones and weights) step by step, and people replying to the guide said rigging animals with AI alone is overhyped. Our animals mostly need to stand there and lift a hoof, so keep that simple when we get there.

## The pilot: the starter hoof pick (Dec 1)

Liam picked the starter hoof pick over the hammer (it's the tool on screen most). How it went:
- `blender/hoof_pick/parts.json` (Liam OK'd it) → `build.py` → `godot/models/hoof_pick.glb`, with `preview.png` (four views) written on every run. The rules for every model are in `blender/CLAUDE.md`.
- Three fix rounds against the parts list: the triangles went from 1,232 down to 1,158 (budget 1,200), and the hook was widened from 1.5 to 2.5 cm. It came out 17.2 cm long, because the parts' own sizes added up to more than the first guess.
- In the game, it's scaled ×2.2 to today's pick's length. The first try turned the hook into the hoof, the way a real pick digs, which hid it from the camera. Now it curls mostly side-on, opening down and to the left (Liam's correction).
- **Liam chose B, the Blender pick.** (It was later replaced by the wooden-handled pick and deleted; see below.)
- The whole loop (script, render, check, export, import) takes under a minute a round, all without opening Blender.

## The other three picks (Dec 1)

Liam asked for agents. Three agents each drafted one pick's parts list (wide pick, broad scraper, hoof plow). Liam OK'd all three, and then each agent built its own in parallel. They each wrote only into their own `blender/<tool>/` folder, and the game side was done here. All three matched their lists in one round. What came up putting them in the game:
- **Wide, flat working ends** (spade, blade, plow) lie across the screen like the code-built ones, with the blade rising toward you (`"blade": true` in `picks.gd`). A hook shows side-on instead.
- **Full-metal steel shows black** in the barn's dim light. All three were rebuilt with the game's own steel (metallic 0.35); this is now a rule in `blender/CLAUDE.md`.
- The test shots had to force the pick visible, because the pick hides while the mouse rests.


## The wooden-handled line (Dec 1)

Liam swapped the pick line for real tools (hoof pick → loop knife → hoof knife → a machine) on one shared wooden handle, from his photos. One agent per tool built it, each with a fresh critic and 3 rounds:
- **Approved by Liam:** the wooden hoof pick (1,178 triangles), loop knife (1,176) and hoof knife (1,120). They're the versions the game now uses.
- **What the critics caught most:** the tang showing at the front, flat sawn handle fronts, chunky rivets, and on the hoof knife a blade that read as a claw. The fixes became the shared "finishing details" in `blender/CLAUDE.md`.
- **The hoof knife's hook tip** read as a round knob close up; a fourth round (Liam asked) opened the curl and cut the tip flat.
- **The top tier** was a power drill with a wire wheel. Liam then chose a Hoof Boss-style disc grinder with a wooden grip (`blender/hoof_grinder/`); Liam approved it after a fresh critic and a fourth round, held turned over (the steel head on top of the disc).
- **Clean-up:** once the line was approved, Liam had the old versions deleted (the code-built picks, the red-grip pick, wide pick, broad scraper, hoof plow, drill and both brushes, with their folders and models), and M stopped flipping versions. Git's history keeps them.
