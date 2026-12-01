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

## First step when we start

A pilot on one tool we already have (e.g. the farrier's hammer): Liam gives its rough size or a picture, Claude writes the parts list for his OK, builds it with a script, exports a `.glb`, and it goes into the game as a switchable version next to today's code-built hammer.
