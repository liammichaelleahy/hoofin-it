# Hoofin' It – Build Plan (for Claude)

What has to be built to turn the Godot port of the demo into the full game, in order. Written for Claude to work from in future sessions. The *what* comes from [design-doc.md](design-doc.md) (story arc, pacing) and [ladder-draft.md](ladder-draft.md) (animals, tools, prices); this file is the *how and in what order*.

**House rules still apply (see CLAUDE.md):** one new idea at a time, Liam play-tests each piece before the next, design decisions go to Liam (the "Ask Liam" lines below), and visual choices are shown as switchable versions side by side. Commit and push each approved piece.

## Where things stand (Dec 5, 2026)

**Changed Dec 26 (Liam): five days, four pints, about 2 and a half hours.** A short first day ($50, Quarter Horses only) ends by itself with a plain vanilla pint; the four days below each move back by one, and the goals are lower. Details are in [project-notes.md](project-notes.md). Everything below uses the old day numbers.

**The game's shape changed on Dec 5 (Liam): four days, three pints.** The full design is in the design doc ("End of the day: the kitchen"). In short:

- **Four days**, no clock: day 1 horses (a short tutorial day, about enough for the loop knife and hoof rasp), day 2 the farm animals, day 3 the far-flung ones, day 4 the mythical creatures, then the ending.
- **Reaching the day's money goal** (money earned that day) lets you head home whenever you like. Money carries over.
- **Animals arrive by chance**: each day starts on its most basic animal, and every hoof makes the next one up a little likelier, with a loose guarantee.
- **Three pints** (after days 1–3), each giving 3 points for 3 mix-ins with 3 levels (cookie dough: pay; honeycomb: finds; a third, unnamed: a tougher hoof, taking over the Hoof care line). Buying recipes with money is dropped, and so are caramel and marshmallow.
- **The tool shed starts over after day 2** (days 1–2 share act 1's shed; day 3 act 2's; day 4 act 3's).
- **The field guide (milestone 7) moves to the very end.**

**Built** (the demo and its own rules were cut Dec 26; steps below that mention it are history):
- Milestones 0–3 (rule sets, title, save/load, animals as data, hoof variety, the tweezers and stones), act 1's tool shed with its Blender tools (milestone 4 for act 1), and a Blender leg for every act 1 animal (milestone 5 for act 1).
- From the change of plan: days end at a money goal (stand-ins $120, $600, $1,500, $3,000 in `data/full.gd` `DAY_GOALS`), shown as a goal bar under the money; Head home appears once it's earned; no clock or bell; a run starts with $0. Animals arrive by chance (`DAY_ANIMALS`, `Game.arrival_shares()`, `pick_next_animal()`); the next-animal card and the hoof-count unlocks are gone. The game saves after every hoof. Day changes are a plain fade to black, not Evening and Morning cards. **Waiting for Liam's play-test.**

**Next (Jan 1):** Liam is play-testing the branch `review-fixes` from start to finish, and is up to day 3. What's waiting and what comes next is at the top of [project-notes.md](project-notes.md). The list below is from before days 3 and 4 were built.

**Next, in order (suggested, Dec 5):**
1. **The kitchen's mix-in points:** replace the freezer's recipe shop with 3 points a pint for three mix-in lines, 3 levels each: swirl (chocolate, caramel, salt lick caramel), crunch (peanut brittle, honeycomb, horseshoe toffee) and special (cookie dough, marshmallows, mud pie brownies), named by Liam Dec 13. Perks: swirl pay, crunch tougher hoof, special finds (Liam, Dec 13). Numbers and find tiers settled Dec 13 (design doc). The look is chosen (A, the freezer bins, Dec 13) and built, and the perks are wired in (Dec 13, waiting for Liam's play-test).
2. **The tool shed starting over after day 2**, and the Hoof care line moving into the kitchen.
3. **Balancing act 1** (milestone 6): ✅ the balancing test is built (`-- --balance`, Dec 13) for days 1 and 2. Level 3 now opens with the second pint, and the goals are $500 and $2,500 (Liam, Dec 13). Still to do: real hoof times from a play-test.
4. **Acts 2 and 3** (days 3 and 4): their animals, materials, sheds and legs (milestones 1, 2, 4 and 5 again).
5. Story and endings (8), sound (9), shipping (10), and the field guide (7) last.

**Built Dec 28, waiting for Liam's play-test:** patching up an animal you hurt (spray, powder, bandage, and the medicine out of that hoof's pay; see project-notes.md).

**Still to design with Liam:** stable hands (they were for overnight earnings); what the day number on the title's Continue shows; Hollis's lines for the new days.

**Key code:**
- `scripts/game.gd` (autoload `Game`): run state, the day flow and goals, who comes in next, the tool shed, saving, the ending. The numbers live in `scripts/data/full.gd`.
- `scripts/barn.gd`: the phase controller (`order`, `new_hoof()`, `finish_hoof()`, `pay_mult()`), with phases in `scripts/phases/` and `scripts/shoes/`.
- `scripts/hoof.gd`: the hoof (claws, sole heightmap, frog, heel bulbs) and the Blender legs.
- `scripts/barn/*`: mud materials, finds, stuck stones, tweezers, the grinder's motor.
- `scripts/ui/*`: HUD (with the goal bar), cover (title, cards), tool shed, pause menu, intro, the arrival badge.
- `scripts/kitchen/*`, `scripts/ending/*`; Blender models in `blender/`.

**Self-tests** (run the ones that take pictures in a window, one at a time: with `--headless`, `--test-save`, `--test-unlock` and `--test-unshod` wait forever): `-- --shot` (add `--full` for the full game), `-- --test-ui`, `-- --test-save`, `-- --test-unlock`, `-- --test-unshod`, `-- --test-tug`, `-- --hoof=all`, `--headless ... -- --test-arrivals` (prints how 2,000 pretend days go), `-- --scene=kitchen --test-kitchen`, `-- --scene=ending --test-ending`. Screenshots land in `~/Library/Application Support/Godot/app_userdata/Hoofin' It/` on the MacBook. Every new system gets a self-test flag the same way.

*Below: the original milestones, kept as the record of what was decided and built. Where they disagree with the above, the above wins.*

## Milestone 0: Groundwork (no visible change except the title)

Everything later depends on this, so it comes first.

1. **Two rule sets.** ✅ Done (Dec 1). The numbers live in `scripts/data/demo.gd` (today's values) and `scripts/data/full.gd` (the ladder draft's act 1 tool and recipe prices, the 9-minute shift; horses, finds and Hollis' lines borrow the demo's until milestone 1). `Game.mode` is "demo" or "full", switched with `Game.set_mode()`, and `Game.HORSES`, `Game.TOOLS` etc. always read the active set, so no other file had to change. Until the title's Start button exists, run the full rules with the `-- --full` test flag (e.g. `-- --test-ui --full`).
2. **Title screen:** **Start** runs the full game; **Play demo** runs today's version unchanged. (Decided by Liam.) ✅ Done (Dec 1). Liam chose look C: Start and Play demo as wide stacked buttons the width of the name box, with small Kitchen and Ending buttons on a "Testing" row below. Looks A (one row) and B (two rows) are kept in `scripts/ui/cover.gd`; keys 1, 2, 3 on the title flip between them. The Kitchen and Ending shortcuts always use the demo rules. Continue goes above Start in step 4.
3. **Run-wide counters:** `hooves_total` (every finished hoof, which drives unlocks), the animals met, and the finds collected. Today `Game.hooves` is per day. ✅ Done (Dec 1): `Game.hooves_total`, `Game.animals_met` (breed → hooves finished on it) and `Game.finds_found` (find key → count), updated through `Game.meet()`, `Game.count_hoof()` and `Game.count_find()`, and cleared only by a new run. Keyed by breed for now; milestone 1 can switch to animal ids.
4. **Save/load.** A 4–5 hour game needs it. Autosave at the start of each day (morning card) to `user://save.json`. The title gets Continue. The demo mode never saves. ✅ Done (Dec 1): `Game.autosave()` runs as each shift starts (day 1 and every morning), `Game.load_game()` / `Game.continue_game()` bring it back with the Morning card. Any command-line flag (all the self-tests) switches to `user://save_test.json`, so tests never touch the real save. Liam chose Continue look 4: Continue is the main button and Start becomes New game; look 5 (the run's details under Continue) is kept on key 5. New game with a save asks first ("Start over? Your saved run will be lost."; Start over / Keep my save, with Keep my save selected), as Liam decided.
5. **Full-game shift length:** 9 real minutes per the pacing table. The demo keeps 240. ✅ Done as part of step 1 (`SHIFT_LEN` in each rule set).
6. **Test:** a `--test-save` flag that plays a day, saves, reloads and compares. ✅ Done (`scripts/test_save.gd`).

*Decided:* title look C (stacked) and Continue look 4 (New game).

## Milestone 1: Animals as data, plus the arrival system

1. **An animal definition** replaces `HORSES`:
   - name pool and breed
   - act, size/scale, pay
   - shoes yes/no
   - cloven yes/no
   - layer recipe (which materials, how many layers)
   - stuck things (stones, burrs, barnacles)
   - find table
   - leg look
   - unlock threshold (hooves)
   - field guide text

   ✅ Started (Dec 1): `ANIMALS` in each rule set replaces `HORSES`, with id, name, breed, act, scale, leg, feather, pay, bonus, shod, cloven and unlock (field list at the top of `data/demo.gd`). `Game.animal()` is the animal whose hoof is up. The demo keeps its exact pay; the full game uses the ladder's pay ($12 / $22 / $30) with the full-horse bonus at the demo's ratio ($20 / $37 / $50), as Liam OK'd. Name pools, layer recipes, stuck things, find tables and field guide text get added by the milestones that use them. Animals still take turns; the arrival queue (next) uses `unlock`.
2. **Arrival queue** (replaced Dec 5 by chance arrivals per day, see the top): pick the next animal by weight. New animals are common, and older acts' animals get rarer as you go (decided). Pay comes from the animal, not a tier multiplier. ✅ Done (Dec 1): `Game.pick_next_animal()`. The demo takes turns as before. In the full game a newly unlocked animal you haven't met comes next; otherwise it's a weighted pick among the unlocked ones (`NEWEST_WEIGHT` 3 for the newest, 1 for older ones in its act, `OLDER_ACT_WEIGHT` 0.5 for earlier acts; first guesses, to tune in milestone 6). Hollis' "Clydesdale next" only plays when the Clydesdale really is next. Self-test (no window, under a second): `--headless --path godot -- --test-arrivals`.
3. **Phase list per animal:** `barn.gd ORDER` is built per hoof. Unshod animals skip `shoeOff`/`shoeOn` (goats, cows, bison, moose, water buffalo, satyrs, hippocampi). ✅ Done (Dec 1): `barn.order` is set in `new_hoof()` from the animal's `shod` (`ORDER` or `UNSHOD_ORDER`: pick, rag, trim). Self-test: `--test-unshod`.
4. **The unlock moment:** when `hooves_total` crosses a threshold, the next new animal arrives with the spinning yellow sunburst behind it, plus a name card and a Hollis line. Build it as its own UI piece (`scripts/ui/unlock.gd`) so it can be triggered from a test flag. ✅ Done (Dec 1): `Game.animal_arrived` fires on a newly unlocked animal's first hoof (full game only; not the starting horse). Liam chose look C, a small sunburst badge with the name card at the top that pops in and fades after about 3 s without stopping the clock. A (big reveal) and B (behind the hoof) are kept; in the barn, keys 7/8/9 switch looks and U replays. Self-test: `--test-unlock`. Still to do: Hollis' line for it (write with Liam).
5. **Start with act 1 only:** pony (a scaled horse, the easiest), then donkey, goat, draft horse, cow and Clydesdale, one at a time with Liam testing each. Horse, draft and Clydesdale exist already (the draft was dropped from the full game Dec 9, Liam: too like the Quarter Horse). Pony added (Dec 1, waiting for Liam's play-test): "Placeholder · Pony", 0.85 size, light dun leg, $10 a hoof, $17 bonus, arrives at 6 hooves.
   Donkey added (Dec 1): "Placeholder · Donkey", 0.82 size, grey-brown leg, $14 a hoof, $23 bonus, arrives at 14 hooves. For now it has the normal mud and hoof shape; its dry grit and small upright hoof come with milestone 2. Mules (a variant) later.
   Goat added (Dec 1): "Placeholder · Goat", 0.7 size, pale leg, $16 a hoof, $27 bonus, arrives at 22 hooves, no shoe steps. Its two-part cloven hoof (and edges that fold over the sole) come with milestone 2; for now it has the normal hoof shape.
   Cow added (Dec 1): "Placeholder · Cow", 1.12 size, dark leg, $25 a hoof, $42 bonus, arrives at 42 hooves, no shoe steps; cloven hoof with milestone 2. **All seven act 1 animals are now in the full game** and arrive in the ladder's order (the arrivals test checks it). What's left for act 1 animals is milestone 2's look and feel: the donkey's grit, the goat's and cow's cloven hooves.
   - **Names (Liam, Dec 1):** new animals are called "Placeholder" for now. Later: generate a long list of names that get assigned at random (the "name pool"), instead of one fixed name per animal.
   - The save stores the animal's id, not its place in the list, so new animals can be added anywhere without breaking saves.
6. **Test:** `--test-unlock` jumps `hooves_total` past each threshold and screenshots each arrival.

7. **Progress toward the next animal (Liam's design, Dec 1):** ✅ Done, then **removed Dec 5** (Liam: animals arrive by chance instead). Bottom left in the barn (full game only), a card shows a dark silhouette of the next animal to unlock with a slim bar and "2 / 6 hooves" (Liam chose B, the bar; A, "4 hooves to go" in words, is kept on key 4). When you reach it, the silhouette fills in with colour ("Unlocked! Pony") for about 3 s, then the next animal's silhouette takes its place; the card goes once every animal has come. Hollis now speaks from just above it. The silhouettes are placeholders built from simple shapes (`scripts/ui/silhouette.gd`, a few numbers per animal) until there is real art. In the same change, the full game dropped the cleaning % bar ("screen filler") and the top-left name and "Saved of $1,500": the money stands alone. The demo keeps all three. In the barn: 4/5 switch versions, 6 replays the fill-in. Self-test: `--test-next`.
   - **Later:** a Gallery button under the card, once there is a gallery.

*Decided:* the sunburst look (C, badge); the next-animal card (B, bar).

## Milestone 2: Hoof variety

1. **Materials:** generalise `hoof.gd`'s three fixed layers (crust, packed, muck) into a list per animal. Each material has:
   - a colour and texture (`scripts/barn/tex.gd`)
   - a scrape sound (`Sfx`)
   - how it behaves under the pick (normal; ice that chips in flakes; clay that sticks and grows the clump faster; glitter that sparkles off)
   - which layer finds hide in

   Animals can have extra layers (the minotaur).

   ✅ Done (Dec 1): the materials list is `scripts/barn/mud.gd` (`MATERIALS`: name, colour, scrape sound, `pick` behaviour, `finds`). An animal lists its own stack in ANIMALS as `"mud": [...]`, top first; without one it gets crust, packed mud, muck. Any number of layers works (one more layer every 0.3 of mud thickness). The hoof, the pick's crumbs and sounds, the rag's crumbs and the finds all read from it. Nothing looks different yet: the `--hoof=all` fingerprints matched exactly before and after. Still to come with their materials: per-material textures (today the whole sole shares one grit texture) and the pick behaviours other than "normal".
2. **New materials, in ladder order:** dry grit (donkey), ice (reindeer), rice-paddy clay (water buffalo), prairie clay (bison), bog muck and pond weed (moose), moss (satyr), rainbow glitter crust (unicorn), shingle grit (pegasus), sand and seaweed (hippocampus), labyrinth stone dust (minotaur).
   - **Dry grit (donkey):** ✅ Liam chose **A, sand** (Dec 1). The versions were A sand (pale tan, fine, a sandy hiss), B gravel (grey-beige with light pebbles, a crunch), C red dust (ochre, a soft dusty scrape). The donkey's stack is grit, grit (a shade darker), packed mud: with grit only on top it showed as a few patches on dark mud. In the barn, G flips versions on the donkey; `-- --hoof=all` shoots them (`hoof_donkey_A.png` etc.). Materials can now be speckled (`grain`, `pebbles` in barn/mud.gd).
3. **Cloven hooves:** two small soles side by side with a gap. This needs new outlines in `hoof.gd` (two `OUTER`/`INNER` shapes, no frog or a small one) and a sole mask that handles two parts. Trimming (`scripts/phases/trim.gd`, `scripts/shoes/rim.gd`) has to follow two rims. The two-piece shoe (ox, minotaur) is two shoes, one per half.
   - ✅ **Done Dec 1; Liam chose claw shape B, pointed.** a hoof is now a list of claws (`hoof.claws`): one for a horse (unchanged, fingerprints match), two mirrored ones for `"cloven": true` (goat, cow), each with its own wall and cupped sole, no frog. The hoof rebuilds when the animal switches between the two. The trimming rim splits its 160 points into one loop per claw, and both walls must be trimmed (`--test-unshod` checks it). Two shapes: A beans (even, rounded, a straight gap) and B pointed (toes meet in a point at the front, the gap opens toward the heels); K flips them in the barn. Not done: the two-piece shoe (`rim.shoe_order()` only follows the first claw), for the ox and minotaur later.
4. **Big hooves and feathers:** the Clydesdale's feathering exists; the moose and minotaur need bigger soles (more scraping), not just a bigger model.
5. **Test:** a `--hoof=<animal>` flag loads one animal's hoof directly for screenshots. ✅ Done (Dec 1): `-- --hoof=goat` opens the full game's barn on that animal (to play with); `-- --hoof=all` screenshots every animal's hoof with the same fixed-seed mud to `user://hoof_<id>.png`, prints a fingerprint of each, and quits.

*Decided:* dry grit is sand (A); cloven claws are pointed (B). *Ask Liam:* each new material's look and feel (one at a time, versions side by side).

## Milestone 3: The extraction tool

1. **Finds stop popping on their own** in full mode (the demo keeps the pop). They glint once exposed and stay put until pulled. ✅ Done (Dec 1): `finds.gd` marks a bare find `exposed` (with a ding and, the first time, a hint). **A find you never pull out is lost** when the hoof is finished, with its money (Liam, Dec 1; `finds.lose_all()`, quietly: Liam cut the "Left behind" notice). The tweezers work right up to the last nail (trim and shoeing too; Liam, Dec 1), so a find the rag uncovers at the end can still be pulled. The demo still pops everything out.
2. **Drag to tug** (decided): grab, drag away, it resists and wiggles, then pops free. Reuse the nail-pop feel from `scripts/phases/shoe_off.gd`. ✅ Done (Dec 1): `scripts/barn/tweezers.gd`. The find leans after the mouse and wiggles harder as you pull (creaks), and comes free after 120 px of drag with the nail-pop sound and the usual ding and pay; let go sooner and it settles back. Works while scraping, wiping or trimming. Self-test: `--test-tug`.
3. **Stuck things** use the same tool: stones, burrs and barnacles sit on top of the mud and must be tugged out.
   ✅ Stones done (Dec 1): Liam chose to give the act 1 animals a stone now and then (burrs come with the bison, barnacles with the hippocampus). `scripts/barn/stuck.gd`: about 1 hoof in 3 (`STONE_CHANCE`, a first guess) comes in with a stone on top of the mud. The mud under it can't be scraped or wiped (`hoof.blocked`), so the hoof can't come clean until it's out; it takes a longer tug than a find (170 px against 120), flies off and pays nothing. The first time, a hint says what to do. `--test-tug` covers it. Open to tune: how often, how hard, and whether Hollis says anything.
4. **Switching to the tool:** ✅ Liam chose **A, auto** (Dec 1). The versions (X flips them in the barn): A auto (the pick turns into tweezers while you hover a bare find), B key (T swaps them), C tray (Pick and Tweezers buttons at the bottom of the screen).
5. ~~**Tool tiers per act:** tweezers, then forceps, then a grabber.~~ **Cut** (Liam, Dec 1): the tweezers don't upgrade.
6. **Test:** extend `--hoof=` to bury a find and stuck things, and script a tug.

*Decided:* the tweezers come into your hand automatically when you hover a bare find (A). A find left in is lost.

## Milestone 4: Three tool sheds

1. **`TOOLS` becomes per act,** with the same lines (pick, trimming, hoof care, shoeing) and act-specific names, tiers, prices and effects from the ladder draft. Every ladder climbs real tool → better real tool → over-the-top machine, with no "same but bigger" tiers (Liam, Dec 1); act 1's pick line is hoof pick → loop knife → hoof knife → hoof grinder (four tiers, no plow, no brushes; the hand tools share wooden handles), trimming becomes nippers → hoof rasp → electric trimmer, and shoeing rounding hammer → driving hammer → power nailer.
2. **The tool in your hand** follows the current animal's act: an old act 1 horse in act 3 gets your maxed act 1 tools.
3. **The tool shed UI** (`scripts/ui/tool_shed.gd`) shows the current act's shelf. Earlier acts' shelves stay visible for leftover purchases, maybe as tabs.
4. **Models:**
   - act 2 is expedition gear (dark steel, rope-wrapped handles, brass)
   - act 3 is bronze, then silver, then gold, with Hephaestus pieces on top
   - the steam plow, trident and lightning trimmer each need their own effect (the plow is cut from act 1, so act 2 and 3's top picks get redrawn under the new rule too)

   This is a big art job; do one tool line at a time. A Blender route for the tools is planned in [blender-notes.md](blender-notes.md).

*Ask Liam:* the act 2 and act 3 tool looks (versions side by side).

## Milestone 5: Animal models (the biggest art job)

Each animal needs a leg and hoof that reads clearly in the PS2 look: a horse leg in brown, grey or white; donkey; goat; cow; reindeer; ox; water buffalo; bison; moose; centaur (a horse leg, plus a human top half in the arrival shot); satyr; unicorn; pegasus (wings flutter if you scrape too fast); hippocampus (a fish tail in view); minotaur. The barn scene shows mostly the hoof and lower leg, so the legs come first; full bodies are only needed for the unlock moment and the field guide.

Decide early whether they're built in code (like now) or in Blender. **See [blender-notes.md](blender-notes.md)** for the plan: headless Blender scripts for measurable things (tools, props, likely legs and hooves), a 3D generator then Blender cleanup for full bodies, a rules file, measurable references and a pilot on one tool first. The design doc's character target (MGS2-level humans) already says the ending's people need real models.

*Ask Liam:* each animal's look, act by act.

## Milestone 6: Economy, idle income and the balancing page

1. **Plug in the full-game numbers** from the ladder draft (pay per animal, tool prices, unlock thresholds).
2. **Stable hands:** three hires ($300, $1,500, $4,000) that earn about $60, $250 and $700 a day. They show up on the evening card. Not designed beyond that.
3. **Balancing page:** a page (or a headless Godot run) that reads the same data and simulates a run: hooves per day as tools improve, money over time, when each animal and tool lands, and total length. Show it to Liam as a chart so the numbers can be tuned before long play-tests.
4. **Recipes carry across acts** (decided). There are only four now; more could come from the design doc's themed mix-ins if act 2/3 need money sinks.

*Ask Liam:* what savings are for and what the top-left readout shows, now that the reward pays for the shop (open); how stable hands look and work.

## Milestone 7: The field guide

**Moved to last (Liam, Dec 5):** built after all three acts are done.

A book of every animal and breed met, plus every find pulled out, each with a short cute description. Undiscovered entries show as silhouettes. It's opened from the pause menu or the evening. Descriptions are written with Liam, and it needs the save data from milestone 0.

*Ask Liam:* how it looks (a leather-bound book fits the saddle-stitch UI).

## Milestone 8: Story and the ending

1. **Hollis through the acts:** Liam's sketch (Dec 13): Hollis talks to you at the start of each day. Day 1, welcome to the farm and the stakes (he knows you're here until you can afford your ice cream shop), then a little tutorial on the first shoe. Day 2, the local farmhands are bringing their other animals by, because you've been so good with the horses. Day 3, people come from far and wide, and you'll need a fresh set of tools. Day 4, something funny about the mythical creatures. **How he says it (Liam, Dec 13): the big moment.** The barn dims and stops, and his lines type out big near the bottom with his portrait; a click goes on. Liam will tweak the look. (The corner-card version is kept in the pause menu to compare.) `ui/day_talk.gd`, words in `data/full.gd` DAY_TALKS (Claude's stand-ins), test `-- --full --day=1 --talk-test`. Next: the words, written with Liam, and the first-shoe tutorial. Hollis doesn't need to be in each ending (Liam).
2. **Built (Dec 13, waiting for Liam's play-test): the golden nail.** On day 4 there's no Head home: reaching the goal says just "Goal reached!", and the next hoof always holds a glowing golden horseshoe nail (a golden glint shows through the last two layers of dirt). **It's scripted, so it can't be missed** (Liam): finish the hoof with it still in and it lifts itself out. **Pulling it stays in the barn, no card** (Liam): the nail floats to the middle of the screen, turning and gleaming, the barn behind goes soft (depth of field), the money and level cards fade away, the screen shakes with a deep bell, and a voice from the heavens speaks one line at a time (click to hurry it): "Hello there. You found the nail." / "This nail was forged in the fires of Hephaestus himself. You have proven yourself the most worthy farrier." / "As your reward, we invite you to join us on Olympus." Then two buttons: **Join them on Olympus** (a stand-in "The end" card until that ending is designed) or **Stay, and open <your shop>** (opening day). The wording and "Hephaestus" are my picks for Liam's "the fires of whatever". `barn/golden.gd`. Test: `-- --full --day=4 --hoof=centaur --golden-test` (add `--golden-miss` to finish the hoof with it in, `--golden-return` to take the shop). **"Drag it out" hints only before your first pull** (Liam, Dec 13: less text on screen): the tweezers hint, and the stone and pond-weed hints, only show if you've never pulled anything out of a hoof. Original plan: **The scripted find** on day 4 (the game ends with day 4, Liam, Dec 13; was after about 300 hooves): an ordinary hoof holds something from the gods. You tug it out with the extraction tool and get the choice: return it for a reward (enough for the shop) or ascend to Olympus. The object is still open. **If you miss it** (finish that hoof without pulling it out, so it's lost like any find), **it comes back every few hooves until you pull it** (Liam, Dec 1). When on day 4 it turns up is open.
3. **The shop ending:** the existing opening-day scene (`scripts/ending/*`), now paid for by the reward. The shop name is open: you might not name it at the start, and it might be "Hollis'".
4. **Rebuilt Dec 27 from Liam's idea (see project-notes.md), and Liam picked the new one. What follows is the first version, now deleted.** **Built (Dec 13), designed by Claude while Liam was away. Liam: keep the idea, tweak it after his play-test. The Olympus ending** (`scenes/olympus.tscn`, `scripts/ending/olympus.gd`). "Join them on Olympus" flashes the barn to white. You rise up through the clouds at sunrise to a round marble temple (a tholos: three steps, ten columns, a gold-trimmed roof) standing on a sea of cloud tops. Inside, the golden nail stands over a golden horseshoe on a marble anvil, with a golden hammer beside it. The voice: "Welcome to Olympus, farrier." / "Every hero here has a place among the stars. Set the nail, and earn yours." Three clicks on the anvil hammer the nail home (sparks, a small shake). Then the shoe lights up and flies out between the front columns, over the roof and up into the sky while night falls, and becomes a constellation of nine stars in a horseshoe, joined by faint lines: "The Farrier. Among the stars, for all time." (Greek heroes were put among the stars.) Then "The end / You rose to Olympus. / The Farrier shines among the stars. Thanks for playing." with Play again. No money cards on screen; Hollis isn't in it. The idea stays (Liam, Dec 13); the details are open to tweaks after his play-test: the temple, the wording, the three blows, the constellation. Test: `-- --scene=olympus --test-olympus`; the barn's `--golden-test` now follows Join into Olympus.
5. Both endings lead to the end card; maybe free play afterwards (design doc ideas).

*Ask Liam:* the object, both endings' content, and the shop naming.

## Ideas to talk through (Liam, Dec 29)

Nothing here is built or decided yet: ask Liam first.

- **Making the ice cream:** a scene at the end of each day, before your scoop, where you make it. Liam wanted this
  earlier too. It might be another place to reuse the mechanics from the horseshoe steps.
  Liam's photos for the maker's shape, and what they share, are in `blender/ice_cream_maker/ref/`. **Waiting for Liam to brainstorm their own ideas** (Dec 30): Liam turned down all five of Claude's storyboards, the nightly scenes and the shop endings (`docs/ideas/ice-cream-ideas.md`). Build nothing here till Liam has an idea.
- **The shop uses all the mechanics**, the way the Olympus ending does.
- **The medicine brand is picked and built** (Dec 29): Old Nag, in red. The three options are in `docs/ideas/medicine-brands.png`.

## Milestone 9: Sound and music

Follow the checklist in [project-notes.md](project-notes.md) ("Still to finish"):
- the peel creak, kitchen sounds, finds, getting paid
- a volume pass
- background music (Liam's dad's guitar)

Then add sounds for every new material, tool and animal as they're built. All of them are picked in `tools/recordings-lab.html` and registered in `scripts/sfx.gd`.

## Milestone 10: Ship (PC, Steam)

- Remove the testing shortcuts (the title's Kitchen and Ending buttons) from release builds.
- Add a settings menu (volume, fullscreen, resolution).
- Make an export preset and a Steam build.
- Ship the font licences with the game (`godot/ui/fonts/OFL-*.txt`) and a credits screen (Kenney sounds are CC0; credit them anyway).
- Run a full play-test (the target is about 3 hours, Liam, Dec 13).

## Suggested order

Milestones 0 → 1 (act 1 animals) → 2 (act 1 materials: grit, cloven) → 3 → 4 (act 1 shed with extraction) → 6 (balancing act 1). That gives a complete, tuned act 1. Then repeat 1, 2, 4 and 5 for act 2 and act 3, then 8, 9 and 10, and the field guide (7) last (Liam, Dec 5). The act-as-a-day change (above) gets designed before balancing, since it changes what the numbers are tuned around. Sounds (milestone 9) can slot in between whenever Liam wants a break from systems.

**Days 3 and 4 planned (Liam, Dec 13):** day 3 has five animals in this order: reindeer, bison (dry clay that cracks off), water buffalo (wet mud that smears), ox, moose. Day 4 has six: centaur, satyr or faun, pegasus, hippocampus, unicorn, minotaur. Reaching day 4's goal puts a golden horseshoe nail in the next hoof, which leads to the ending. Act 2's and act 3's tool lineups are decided (design doc). Still to design: each animal's pay, the tool prices (from the balancing test), and what each ending shows.

**Day 3, first step built (Dec 13, waiting for Liam's play-test):** day 3 now exists. The six act 1 animals come in as the breather, then the reindeer (stand-in pay $45, guaranteed by hoof 12). Its hooves hold three layers of ice over packed mud: white on top, bluer deeper down, with white chips flying off. The tool shed starts over on day 3 with act 2's tools (stand-in prices, about $5,000 in all), and the ice chisel and mud scraper crack all the ice in one pass. Not yet: the other four day 3 animals, act 2's tools still look like act 1's in your hand, earlier animals don't get their maxed act 1 tools, the ice uses gravel's crunch sound, and day 4 borrows act 2's shed. Test: `-- --full --hoof=reindeer --day=3 --ice-test`.

**Day 3, the bison (Dec 13, waiting for Liam's play-test):** second through the door on day 3 (by hoof 20 at the latest; stand-in pay $55). Its hooves hold two layers of dry prairie clay over packed mud. The first stroke over clay only cracks it, drawing a dark web of cracks. The next stroke breaks it out in a chunk wider than the pick, and a few big pieces tumble off. The steam plow clears it like everything else. Clay uses packed mud's sound for now. Test: `-- --full --hoof=bison --day=3 --clay-test`.

**Day 4 begins (Dec 13, waiting for Liam's play-test):** act 3's tool shed (`TOOLS_ACT3`: bronze, silver, gold; stand-in prices about $10,000) takes over on day 4 and the tools start over again. The centaur comes first (a plain horse hoof, shod; stand-in pay $120), then the satyr (small cloven hooves full of green forest moss with little mushroom caps and bits of dark vine; stand-in $130). Then the pegasus (slate-grey shingle grit with white feathers and dark tar-paper bits; work too fast and it flutters: the hoof jolts and a puff of feathers drifts off, no text popup (Liam); stand-in $140; test `-- --full --hoof=pegasus --day=4 --flutter-test`). Then the hippocampus (a crust of barnacles that takes two strokes, one to crack them and one to pop them, or one tap with the silver pick, over sea sand flecked with green seaweed; stand-in $150; its pearl finds aren't built yet). Then the unicorn (a glittery rainbow crust whose colour drifts across the sole, sparkling off in every colour; the golden scraper peels it in a sheet wider than the pick; stand-in $165; gemstone finds not built yet; test `--unicorn-test`). The unicorn's coat is light pink (Liam). Last, the minotaur (huge cloven bull hooves, four layers of labyrinth stone dust over packed mud; a gouge costs 25% of the pay instead of 15% and the hoof stamps twice as hard; stand-in $190). Still to come: pearls and gemstones, act 3's tool looks, and the golden nail ending.

**Day 3 is complete (Dec 13, built by helpers, waiting for Liam's play-test):** the ox is the first cloven animal that wears shoes: a half-shoe on each claw, peeled one at a time, with 3 nails each down the outer wall; the twin nailer drives a nail in both halves with one hit (test `-- --full --hoof=ox --day=3 --ox-test`). The moose is day 3's finale: four layers of dark bog muck flecked with pond weed, plus 3 strands of pond weed lying across it that block the pick until you grab and drag them out like a stone; the camera pulls back a little for its huge hooves (test `--moose-test`). Stand-in pay $65 and $80. Day 3 arrives reindeer, bison, water buffalo, ox, moose.

**The balancing test covers all four days (Dec 13):** `-- --full --balance` now plays days 1-4, with each act's shed and guessed pick times for each new mess (`MESS` in balance.gd). With today's goals ($500, $2,500, $6,000, $12,000), days 3 and 4 are far too short (about 34 and 26 minutes; the whole game about 2 hours 15). Hitting 20/40/55/65 minutes needs about $350, $2,340, $12,500 and $59,000. Act 3's shed is bought out about 5 minutes into day 4, so its prices look too low. **Decided (Liam, Dec 13): day goals $500, $2,500, $12,500, $60,000** (each five times the last). With every animal in, the test gives days of about 27, 41, 57 and 66 minutes (one of each in the pint), about 3 hours 15 in all; all-pay pints make it about 2 hours 55. **Decided (Liam, Dec 13): act 3's tools cost three times the stand-ins** ($30,600 in all: silver pick $1,800, golden scraper $4,800, trident $9,000; silver shears $2,000, lightning trimmer $5,500; silver hammer $2,500, Hammer of Hephaestus $5,000). The shed now sells out about minute 41 of a 77-minute day 4; the whole game is about 3 hours 25 (one of each in the pint), about 3 hours 5 with all-pay pints. **Decided (Liam, Dec 13): animal pay is a climbing ladder.** The pay table (`-- --full --balance --pay-table`) showed day 3's messy animals paying only 60-70% of the reindeer's rate per minute, and the satyr paying twice the centaur's. Now each new animal of a day pays about 15% more per minute than the one before: reindeer $30, bison $65, water buffalo $75, ox $110, moose $155; centaur $130, satyr $75 (small, quick hooves), pegasus $165, hippocampus $180, unicorn $205, minotaur $315. Days stay about 27, 41, 55 and 78 minutes, the whole game about 3 hours 25. Also fixed: the minotaur had no "comes in by" hoof and almost never came (now by hoof 36). Not modelled: the pegasus's flutter and the minotaur's harsher gouges. **Decided (Liam, Dec 13): the swirl (pay) mix-in has even steps, +60%, +120%, +180%** (it was +25%, +75%, +200%). The mix sweep (`--mix-sweep`) found pay-first and finds-first already finished together; one of each lagged because the jump to the third swirl level let whoever reached it a day early race ahead. Now the gap is 12 minutes (186 against 198), down from 23. The test now guesses gouges too (1 hoof in 8, crunch takes a third off per level). Day lengths, one of each: about 27, 35, 48 and 82 minutes, about 3 hours 20. Days 2 and 3 are now a few minutes under target; the goals could be nudged. **Decided (Liam, Dec 13): finds by type of animal.** The horses and farm animals (act 1) keep today's finds. The wild animals (day 3) have their own set worth 3 times as much: pine cone, river pebble, wolf tooth, brass compass, sleigh bell, trapper's knife, silver spur, gold pan nugget. The mythical ones (day 4) have a set worth 6 times as much: sea glass, olive pit, bronze drachma, golden feather, pearl, laurel wreath, gemstone, tuft of golden fleece. An animal's act picks the set, so a horse on day 4 still has horse finds. Each new find has a simple model and icon (see them all: `-- --full --finds-gallery`). The balancing test then gives, one of each: days of about 27, 35, 45 and 73 minutes, about 3 hours 5; the plans are within 13 minutes of each other (finds first is now slightly the fastest). **Decided (Liam, Dec 13): day goals $500, $3,000, $17,500, $60,000** (days 2 and 3 raised from $2,500 and $12,500). Days now run about 27, 40, 55 and 69 minutes with one of each in the pint, about 3 hours 15 in all; about 3 hours 5 with all-pay or all-finds pints. Act 3's shed sells out about minute 29 of day 4.

**Day 3, the water buffalo (Dec 13, built by a helper, waiting for Liam's play-test):** third on day 3 (by hoof 24; stand-in $60). Two layers of dark, glossy wet paddy mud over packed mud. When the pick takes wet mud off near its edge, it smears a thin wet layer onto a point or two just past the pick (40% of the time, at most once per point), so you go back over it; smeared spots show as paler streaks. The mud scraper and steam plow don't smear. Test: `-- --full --hoof=buffalo --day=3 --buffalo-test`.
