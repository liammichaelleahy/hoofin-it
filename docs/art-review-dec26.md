# Liam's review of the art overhaul (Dec 26)

Liam went through every scene. Verdict: **make it the main game, then fix these** (merged into
`main` on Dec 26; the fixes are on the branch `review-fixes`). **All built Dec 26, waiting for Liam's play-test.** What each fix turned into is in "What Liam should
look at" below.

## Settled: keep as is
Painted pixels, brightness and colour, the cast-iron hoof stand (final), the new shoe, the golden
nail, day 1 and 2 animals, the act 1 hammers, the kitchen room, the outside of the shop, the finds,
the painted menus with Hoofin Slab + Plain and plain text, buttons, Hollis's face and where his words
sit, popups. The other pixel styles, holders, menu styles and fonts can go.

## Fix
**Barn and tools**
- [x] No tool may vanish when it's off the hoof (the rag blinks out between hoof halves).
- [x] The rag should be painted pixels like everything else.
- [x] Picks should pull mud from where the blade is rounded, not the tip (hoof pick, loop knife, trail
  pick, bronze and silver picks). The hoof knife, ice chisel and mud scraper already feel right.
- [x] A slight pressing-in movement while a pick is held down.
- [x] Far too wide: hoof grinder, electric trimmer, steam plow, angle grinder, trident, lightning trimmer.
- [x] Steam from the steam plow; lightning on the trident; magic on the lightning trimmer and the
  Hammer of Hephaestus; maybe a little on every day 4 tool.
- [x] The draw rasp's red ball: make it read as a handle, or remove it.
- [x] A new day 3 hammer between the Sledge and the Twin nailer.
- [x] The silver shears look like clippers but file like a rasp: make them a rasp.

**Animals**
- [x] Ox moves to day 2.
- [x] Reindeer wears (split) shoes.
- [x] Horses are a fixed share of arrivals, about 33% on day 2 and 50% on day 3, until day 4, with their
  levels raised so they pay about as well as the new animals.
- [x] Ice is tougher: tap to crack and loosen it, a pain until you upgrade. Every special mess should
  come off in its own way.
- [x] Donkey: something like the Bison's baked clay, but easier.
- [x] Moose: about 4 strands of weed, not 3, and it should vary.
- [x] Every day 4 animal needs its own twist, as day 3's have. Claude builds a first version of all of
  them (Liam, Dec 26). Hippocampus: hard to tell when it's clean.

**Kitchen, shop, family**
- [x] Scene viewer: Demo in the kitchen crashed.
- [x] Take "Tonight's pint" off the freezer's tag.
- [x] Pint: less detailed art, closer to the old style; no rotating in the freezer; the label breaks when
  every mix-in is maxed. Liam is unsure, so show versions.
- [x] The scoop is far bigger than the spoon, like a lollipop.
- [x] Crunch and special mix-ins should look like real pieces, a little visible when the lid comes off.
- [x] See the plain vanilla pint before any upgrades.
- [x] Shop: other tubs flat, no scoops on top; the custom flavour's label is too small and runs off; the
  tub goes through the counter when picked up and is see-through when held.
- [x] Family: less cartoonish; they walk through the door; their lines are silly.

## What Liam should look at
- **Picked (Dec 26):** the in-between family (the others are deleted). The pint's label is down to the red band
  and the farm picture, keys **1 and 2** with the freezer open: **one still to pick**.
- **Second round:** Liam is reviewing the fixes in the
  [changes review doc](https://claude.ai/artifact/BiMxe93noNGGEdatpPqAYJ); their first answers are its second tab.
  Refreshed Dec 28: five-day numbers, and rows for the barn, kitchen, shop and Olympus changes of Dec 26 and 27. Also approved by then:
  the tub that lifts clear of the counter.
- **Claude's choices, Liam's to change:** each day 4 animal's twist, the day 2 goal ($3,000 to $3,500), the
  horses' numbers, the Steam nailer and Silver rasp's prices, and the family's new lines (Claude read "their
  lines are silly" as what they say).
- `--test-ui`'s fullscreen line fails on the MacBook when nobody is at it; ask Liam to try F11.

## Talk through with Liam first
- Mud: more consistent layers. One-piece hooves: how the frog looks, where the nail clippings end.
- The old shoe looks "a bit much".
- The barn building up between days, and more to interact with in it.
  - Dec 27: four rough sketches in `docs/barn-ideas.jpg`: A thank-you presents from the animals, B fixing up the barn with your earnings, C the barn takes after each day's animals, D your old tools go up on the wall.
  - **Liam's pick (Dec 27): A and D, with some of C.** "Maybe each time you discover a new animal you get something new that hangs in the back. And the old tools hanging up also looks/feels good. But C is also nice. Maybe they can all fit in somehow." So: every new animal brings a keepsake for the back wall, each tool you replace goes up on the wall, and the seasons show only as small touches round the edges, so the wall stays dark enough to see the hoof.
  - (Built Dec 27, see project-notes.md; waiting for Liam's play-test.)
- (Built Dec 27, see project-notes.md; waiting for Liam's play-test.) Olympus: hammering a constellation into the sky with the barn's own steps (pull the old stars,
  scrape off stardust, pull out an asteroid belt, hammer in new stars), taking divine tools from the
  table first. What's wrong today: one nail for five holes, too big, struck from below, never sinks.
- The tool shed: Liam may come back to this. (The logo is settled: Liam likes today's best, Dec 30.)
