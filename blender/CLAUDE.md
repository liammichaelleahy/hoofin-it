# Blender models for Hoofin' It

How models are made here. The background (two guides, the reasoning) is in `docs/blender-notes.md`.

- **Blender:** `/Applications/Blender.app/Contents/MacOS/Blender` on the MacBook (5.2.2). Check the
  Windows desktop's path before using it there.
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
- **The loop:** after each change, render the preview, list what's off in cm, and fix it. Do at
  most 3 rounds, then show Liam.
- **The game keeps the old version.** Each Blender model goes in as a switchable version next to
  the code-built one.

## Liam's corrections

Every correction Liam gives goes here, so later models don't repeat it.

- **Tools in hand show their working end side-on**, so its shape reads from the camera. The starter
  pick's hook opens down and to the left (Dec 1). A real pick's hook would dig straight into the hoof,
  but that hides it.
