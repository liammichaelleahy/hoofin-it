# Hoofin' It – Project Notes

Working notes for the Hoofin' It prototype: where things live, how changes get made, what's settled and what's next. The full game design is in [design-doc.md](design-doc.md).

## Where things live

| What | Where |
|---|---|
| Playable demo | `index.html` in this repo (one self-contained file) |
| Published demo link | ["Hoofin' It" in Claude](https://claude.ai/artifact/KJCRnUiGyMjAJ4gV7Tb1sx) |
| Design doc (live, editable) | ["Hoof Cleaning Idle Game – Design Doc" in Claude](https://claude.ai/artifact/5UKjHfLx59ygYNRac2e9ZA); [design-doc.md](design-doc.md) here is a snapshot |
| Art style concepts | ["Hoof Game Art Style Concepts" design canvas in Claude](https://claude.ai/artifact/GysN4tjEbQ8mfbajKu7TwX) |
| Intro logo source | ["Lagan Studios Splash" design in Claude](https://claude.ai/artifact/2yeqSZec8zkf1kBvAQMkGq) (refined tower buoy, light and dark) |
| Project copy of the demo | `claude/hoofin-it-demo.html` in the Incremental Game project |
| Progression ladder (draft) | [ladder-draft.md](ladder-draft.md): every act's animals in order and every tool tier, for Liam to mark up |
| Build plan for the full game | [build-plan.md](build-plan.md): what Claude builds next, in order, with where in the code |
| Blender plan (for later) | [blender-notes.md](blender-notes.md): how we'll make models with Blender and Claude when the art milestones come up |
| Full game (Godot 4.7) | `godot/` in this repo. Open `godot/project.godot` in Godot and press F5 (or the ▶ button) to play. Code is in `godot/scripts/`, scenes in `godot/scenes/`, sounds the game uses in `godot/sounds/` (copied from `sounds/`) |

## How we work

- Changes are made to the demo, played in a test browser, and published to the demo link. Once a version is approved it gets committed here, so the repo history is the record of approved versions.
- New, risky features can be tried in a separate test build first and merged once approved. (We did this for the shoes and the rag; everything is merged now, so there is one build.)
- The design doc is updated as decisions are made. When it changes meaningfully, re-export it to `docs/design-doc.md`.
- The long-term target is Godot. This HTML demo is for finding the feel and the look.

## Testing shortcuts

- **Esc** (or the Menu button) pauses: Resume, Sound on/off, Fullscreen on/off, **+$99,999 (testing)**, Main menu.
- **The window** (Godot, Dec 1): it opens at its proper size on a Mac's Retina screen (before, it showed a quarter of the size: the "little rectangle"), can be dragged to any size, and goes fullscreen from the pause menu or with **F11**, **Cmd+Ctrl+F** or **Alt+Enter**. It starts in a window (Liam's call, Dec 1).
- **The picks are Blender models** (Dec 1): wooden hoof pick, loop knife, hoof knife and hoof grinder (held turned over), all approved by Liam, in `blender/<model>/`. Earlier tries (the code-built picks, a red-grip pick, wide pick, broad scraper, hoof plow, power drill, two brushes) were deleted at Liam's request, along with the M key that flipped between versions; git's history keeps them. `-- --pick-looks` shoots each pick in hand (`user://pick_<tier>.png`).
- **Sound:** the electric trimmer's hum and grind play dry, without the barn echo (Liam, Dec 1).
- The title screen has **Skip to the kitchen** and **Preview the ending** (in Godot: the small **Kitchen** and **Ending** buttons on the title's Testing row, which use the demo's numbers).
- In Godot, the title's **Start** runs the full game and **Play demo** runs the demo's numbers. Keys 1, 2, 3 on the title flip between the button looks tried (C, stacked, was chosen). With a save, Continue is the main button and Start becomes New game (key 5 shows the other look tried).
- **Saving (Godot, full game only):** it saves as each day's shift starts, to `user://save.json` (on the Mac: `~/Library/Application Support/Godot/app_userdata/Hoofin' It/`). The demo never saves. Self-tests use `save_test.json` instead. Self-test: `-- --test-save`.
- **Opening the game yourself (Windows desktop):** double-click **Hoofin' It (Godot)** on the desktop, or pick it (starred) in Godot's project list, then press **F5**. To start with a tool already owned, use the command line instead, e.g. `C:\Godot\Godot_console.exe --path godot -- --full --trim=1` from the project folder (`--trim=1` is the rasp, `--pick=3` the hoof grinder).
- **After a pull that brings new models, sounds or fonts:** open the project in the Godot editor once before running the game from the command line. Godot keeps converted copies of them in `godot/.godot/`, which git doesn't carry; the editor makes them, but running the game directly doesn't, so the new things are silently missing. (Or run `C:\Godot\Godot_console.exe --headless --path godot --import`, twice if the first run stops early.)
- Tap the Lagan Studios intro to skip it.
- Remove the +$99,999 button before any public release.

## Current state (demo version 30)

- **Barn, per hoof:** peel off the old shoe from a heel (nails pop as you pass them), pick the mud out layer by layer, scrub the last 5% off with the rag (three or four passes), trim the wall with nippers (every bit must be cut; leftovers glow after a few idle seconds), then nail on a new shoe (three taps per nail).
- **Tool shed** (clock pauses): pick (hook, spade pick, broad scraper, hoof plow), trimming (nippers, wide nippers, electric trimmer), hoof care (hardener, balm), shoeing (farrier's hammer, driving hammer, power nailer). Every tier looks different in your hand.
- **Kitchen:** freezer door sells recipes (red price = can't afford, black = can, green = owned). Turn the pint, pop the lid, eat it in three layers; it melts away at the last 2.5%. The lid goes back on upright and holds a beat before the pint goes in the trash.
- **UI:** game name and savings top left (the full game shows just the money); the day and clock above the money, top left, only during the workday (Liam, Dec 5: moved from top right; no "Shift ends" line, only "Last hoof" and "Shift over" after the bell); shifts run 9 AM to 5 PM (was 7 AM to 6 PM); progress bar shows just Clean or Trim; no pint meter; Hollis is quiet at home; short evening and morning cards; a farm bell ends the shift.
- **Title screen:** follows the device's light or dark mode, like the Lagan Studios intro (the day cards match).
- **Ending:** opening day at your shop, scooping a cone for a kid.

## Decisions made

- One cash value (no separate coins). No reputation stat.
- No stamina; the pint is the nightly ritual. The freezer sells recipes only; tools are bought in the tool shed.
- The shift ends but you finish the hoof you're on.
- Trimming: one bite takes a stretch straight to the line; you must cut the whole wall. Starter nippers bite half the original width; Wide nippers bring it back to the original.
- Removing the shoe is a single heel-to-toe peel. Nail-by-nail pulling and wedge prying were tried and dropped, along with the "nails pre-pulled" and "shoes pre-pulled" upgrades.
- The rag is big, player-driven and scrubs gradually. No automatic sweep, no wet streak, no smudges. It only takes over once you lift the pick; scrape the hoof fully clean in one stroke and there's no rag at all.
- The bare sole starts thin (3 layers, 2 at the frog), so early slips hurt the horse. The hoof hardener brings it to 4 and the balm to 6. Iron sole oil was cut: the hoof plow already can't cut the sole.
- Buttons use the **Saddle stitch** look: leather-coloured, squared corners, dashed stitching inside the edge. Small labels are plain sentence case, not tiny spaced-out capitals. The old Pills look and two other tries (Squared, Painted sign) can still be switched on from the Esc menu's Look button while the menu design pass goes on.
- On-screen text is kept short (full list in [text-to-trim.md](text-to-trim.md)). No tips that just say "tap X"; tips only on day 1, never in the ending. A glow or hop cue on the pint and tub was tried and cut for now.
- Long shop and flavor names stack onto evenly balanced lines; the carton carries no other text.
- The full game is built in Godot as a separate thing from the HTML demo, which stays as the playground for ideas. PC first (Steam), mobile maybe later. It's rebuilt piece by piece in the design doc's order, starting with one hoof, scraping only, and each piece is play-tested before the next. **The whole demo is now ported** (not yet play-tested by Liam): the Lagan Studios intro, the title, every barn phase (shoe peel, pick with sole damage, rag, finds, trim with nippers and electric, shoeing with all hammer tiers), pay and horses, the clock and bell, the tool shed, the pause menu, the evening and morning cards, the kitchen (freezer recipe shop, pint, scooping, trash) and the ending. It was built by four agents in parallel, then combined. Style changes beyond the demo: the nippers' jaws open across the screen and the trimmer disc tilts toward you, a soft glow on the lantern, a subtle scanline and vignette overlay, the UI scales up on bigger windows, and small model details. The demo's fonts (Fraunces, Nunito, Josefin Sans) are bundled in `godot/ui/fonts/` under the free SIL Open Font License; the licence files sit next to them and should ship with the game. Self-tests: `-- --shot` (barn), `-- --scene=shoes/test_shoes`, `-- --scene=kitchen --test-kitchen`, `-- --scene=ending --test-ending` and `-- --test-ui` (whole flow).
- **The hoof rasp** (trimming tier 2, Liam, Dec 4): hold and scrub back and forth along the wall; each stroke files the stretch part way down. A bit filed close to the line counts as done (about 18 strokes a hoof instead of 24), because the last sliver was too thin to see. Dropped: swiping a line across the hoof, and a version where the last 4% filed itself. How much a stroke files and how close counts are at the top of `godot/scripts/phases/trim.gd`. `-- --full --rasp-looks` compares strokes per hoof with and without the leeway.
- **The shoeing tools are the Blender models** (Liam, Dec 4): rounding hammer, driving hammer and power nailer, each tap swinging about the hand. **B** while shoeing flips to the old code-built hammers. Start with one owned: `--hammer=1` (driving hammer) or `--hammer=2` (power nailer); `-- --full --hammer-looks` shoots each in hand.
- **The hoof grinder** (top pick, Liam, Dec 4) keeps the old plow's power: a very wide path that clears every layer and never cuts the sole. It's a motor: the disc rests until you hold the button, then spins up, buzzes (the trimmer's hum at 0.75 pitch for now) and shakes in your hand, and winds down when you let go. Numbers at the top of `godot/scripts/barn/spinner.gd`; `--pick=3` starts with it, and `-- --full --pick-looks` checks the motor.
- **Every tool is held the same way** (Liam, Dec 4): flat across the screen like the hammers, handle 40° below level pointing down and right, side facing you and tipped back a little. Set in one place, `godot/scripts/shoes/kit.gd` (`posed()`, `TOOL_ANGLE`, `TOOL_ROLL`), and used by the picks, trimming tools, hammers and tweezers. "Toward you" (handles coming down-right at the camera, like the old picks) was tried and dropped.
- Story: by the end you choose between the thing you're great at (the hoof work) and the thing you love (the ice cream shop). At the end the gods offer to raise you to Olympus as the greatest farrier hero, or you say no and open the shop. Both choices are equally right, and the ending reflects which you pick; two endings invite a second play-through. You start as a young farmhand Hollis took in at Hollis' Horse Farm. The animals come in three acts (close to home, far and wide, fantastical), each with its own tool ladder that starts over. Other details are open (see the design doc's Story arc).
- Target length for the full game: beatable in 4 to 5 hours (about 25 days). Pacing and price plan are in the design doc.

## To do

- **Real animal looks (milestone 5), started Dec 4 with the horse leg.** The hoof is now turned heels-up like Liam's photos (`hoof.gd` `TURN`; the leg rises from the heels). The Blender horse leg (`blender/horse_leg/`: hairline, heel bulbs, pastern, fetlock and cannon in one tube, ergot, Clydesdale feathers) is in the game on every non-cloven animal, tinted per animal (approved by Liam, Dec 4; the L key that flipped it with the old leg is gone). **The Clydesdale's feathers** (approved by Liam, Dec 5, from his photos `blender/horse_leg/ref/clyde_*`): held up, the hair falls with gravity, so two curtains of flat, overlapping locks hang down each side of the hoof past the toe, a skirt shows below the toe, hair lies over the back of the pastern, and a fringe flops over the heels' edge. Never over the sole. Both sides mirror each other, except the on-screen right curtain hangs closer in (`build.py` RIGHT_IN), as Liam found it bulky. They wear the game's hair texture, seen from both sides (`hoof.gd`). The old 10 stiff locks, a lighter version (too light) and the F switch are gone; git's history has them. **The goat leg** (`blender/goat_leg/`, from Liam's drawings in `ref/`; parts list OK'd Dec 5; 3 rounds and a fresh critic): a hairline round both claws, dark skin in the cleft between them and two small grey dewclaws, in the goat's coat colour. **Heel bulbs are part of the sole** (Liam, Dec 5: they belong to the hoof like the frog, not stuck on the leg): a soft, slightly raised pinkish patch with a grey edge at the heel end of each cloven claw (`hoof.gd` heel, BULB_AT, BULB_SIZE, COL bulb). Only the goat has them (its `"bulbs": true` in `data/full.gd`): Liam didn't want them on the cow (Dec 5), whose soles are plain cream like the photos. The first dewclaws (big, black, with a ring of hair) looked bad and like eyes, so they're smaller, teardrop-shaped and grey with no ring. The `--hoof=all` sheet now also shoots each cloven hoof's bare soles (`hoof_<id>_clean.png`). Approved by Liam (Dec 5) and on the goat; the L switch with the code-built leg is gone. It follows the pointed claws (B), not the beans (A). Taken from the critic: a slimmer hairline and a rounder fetlock; not taken: dewclaws further apart (the drawings put them about 30% of the hoof's width apart) and a narrower cleft (it has to fill the game's real gap between the claws). **The cow leg** (`blender/cow_leg/`, from Liam's photos in `ref/`; parts list OK'd Dec 5 with a **white leg**, as every cow in the photos had, so the cow's leg colour is now `ebe7df` instead of near-black): made from the goat leg's script with a cow's proportions: a leg narrower than the hoof, a shorter pastern, long pointed dark dewclaws set round toward the sides of the leg (straight on they read as eyes), a shaggier hairline. 2 rounds and a fresh critic. Approved by Liam (Dec 5) and on the cow; the L switch is gone. Every animal now has a Blender leg; the code-built leg in `hoof.gd` only shows if a model is missing. In the barn the cow's big hoof puts the dewclaws just off the top of the screen. Not taken from the critic: a rounder cleft (it matches the approved goat). `hoof.gd` OWN_LEGS lists which animals have their own leg. **Trimming cloven hooves** (Liam, Dec 5): the goat and the cow keep the same edge trimming with the nippers as the horses. Asked because real cows are mostly trimmed with a grinder and hoof knife, and goats with hoof shears; Liam chose to keep it as it is.
- **Open heels** (Liam, Dec 4, approved): the hoof wall no longer wraps round behind the frog. It tapers away at each heel, and the frog runs right back between the heels like Liam's photos (`hoof.gd` OUTER, INNER, FROG; the trimming rim skips where the wall has tapered to nothing). The old closed heels are deleted.
- **The sole and frog follow Liam's photos** (Dec 4, approved): a creamy sole with grey smudges that vary per hoof, a thin white line inside the wall, low bars running forward from each heel, dark grooves either side of the frog, and a grey-brown frog with a dark cleft. The grid's jagged steps along the frog are smoothed. Colours are in `hoof.gd` COL, the marks in `_build_heightmap` and `clean_color()`. The demo's flat tan sole and brown frog are deleted.

- **Motor sounds (Liam):** Liam pulled power-tool sounds from online and sent them in another chat; they weren't on the Windows desktop (Dec 4), so check the MacBook. Once they're in `sounds/`, one can replace the hoof grinder's buzz (the electric trimmer's hum pitched down, in `godot/scripts/barn/spinner.gd`) and maybe the trimmer's too.

- **Sounds (Liam):** full pass, under way. We're switching to real recordings from the free Kenney packs (in `sounds/kenney/`, CC0, so no credit is required) where they sound better. Compare them in [tools/recordings-lab.html](../tools/recordings-lab.html), which has to be opened through the local server rather than straight from the file. Barn picks now in the game: nail taps and the new shoe use Metal, light (taps still rise in pitch); old shoe off uses Metal, heavy; the peel creak uses Creak for now, but it sounds like a swingset, so a slower "pulling loose" sound is being picked from the round 2 row in the lab; nails popping out use Tin; the mud clump uses Soft, medium; the rag uses Small leather; the nippers use Wood, light; and the shift bell uses Heavy bell. If a recording can't load, the old code-made sound plays instead. Still code-made: the electric trimmer (low buzz), the horse wince (a short squeal or a trembling whine, at random), finds and getting paid (none of the candidates fit yet). Code-made versions are in [tools/sound-lab.html](../tools/sound-lab.html).
  - **Still to finish (not done yet; don't lose track of this alongside the Godot work):**
    - [ ] Peel creak: pick from the round 2 row, or find one elsewhere.
    - [ ] Kitchen sounds: freezer door, picking up the pint, lid off, lid on, scooping, mix-ins, eating, trash. The rows are ready in the recordings lab.
    - [ ] Find pops out: a better sound.
    - [ ] Getting paid or buying: a better sound.
    - [ ] Check the volumes against each other in a full play-through.
    - [ ] Check that `.ogg` files play in Safari, and work out how the published demo carries the sound files.
    - [ ] Background music (see below).
    - Then carry the chosen sounds over to the Godot version, which uses the same files.
- **Background music:** the plan is cozy guitar recorded by Liam's dad, for a chill feel. His recordings are on his phone and TikTok. Get the originals rather than TikTok copies, clean them up lightly (BandLab mastering, Auphonic or Audacity noise reduction), and get his written OK if the game is ever published. Fallbacks are free banjo and country tracks on OpenGameArt: Gone Fishin', Down The River, and They Called Us Chickenmen.
- Art on the back of the pint.
- Save/load is in the Godot version (full game only); the HTML demo doesn't save.

## Ideas parked for later

- Find rarity that opens up gradually with luck upgrades; a mix-in that unlocks higher tiers of finds; upgrades for mix-ins you already own.
- New animals as you progress: plain horses first, then goats, moose, bison, and finally human feet.
- Themed mix-ins: sugar cubes, apple and carrot, oat feed clusters, hay bale crunch, mud pie ripple, salt lick caramel, horseshoe nail sprinkles.
- After the ending: free play (pick any tools you've unlocked) and challenge mode (replay with restrictions).
- Achievements: hooves cleaned, upgrades bought, opening the shop, a hoof under X seconds, a hoof that pays $0 from too much damage, beating challenges.
