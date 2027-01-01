# Hoofin' It – Design Doc

Nov 28, 2026 · @Liam Leahy

## Concept

Working title: Hoofin' It. An incremental/idle game where you clean out horses' hooves, built on the satisfying hoof-cleaning video trend. Inspirations: Cookie Clicker, Potato Please, and similar clickers.

Design pillar: the single scrape must feel good on its own before any idle systems are stacked on top. One "scrape across" interaction powers two minigames: scraping dirt out of hooves to earn money, and scooping ice cream to earn stamina.

**Story.** You're a young farmhand at Hollis' Horse Farm. Hollis took you in and gave you work, and you're cleaning and trimming hooves to save up for an ice cream shop of your own. The nightly pint is you developing your recipe: each mix-in you unlock becomes part of your flavor. You name the future shop at the start, and every pint carries that name, with a flavor name that grows as you add mix-ins (for example, Vanilla Cookie Dough, then Cookie Dough & Caramel). Money is savings toward the shop, so the long-term goal is opening it (the demo sets the goal at $1,500, shown next to your savings).

**Story arc: good at it, or love it (decided, details open).** At the start the hoof work is just a means to an end: a way to save up for the shop. But as you get really good at it, it becomes fulfilling. People bring you all sorts of animals from far and wide, and taking care of them is noble work that needs doing. So by the end there's a real question: do you give up the thing you're great at for the thing you love? It's a choice at the end of the game, and **both answers are equally right**: either is a valid way to live, and the game doesn't lean toward one. The ending reflects what you chose. Two endings also give players a reason to play it twice, so the game doesn't need padding to feel long enough. **The other path (decided): Olympus.** At the end, the gods offer to raise you to Olympus, where you'll be the greatest hero of all farriers. Or you say no and open your ice cream shop.

**How the choice comes (decided):** a scripted moment on day 4, the last day: **the game ends with day 4** (Liam, Dec 13; this replaces "after about 300 hooves"). **The object turns up when you reach day 4's goal** (Liam, Dec 13): instead of the day ending, the next hoof holds it, so day 4 keeps the same rhythm as the other days and the balancing test can time it. You're cleaning an ordinary hoof and there's something in it that's new and foreign, tied to the gods. You pull it out with the extraction tool, and you're given the choice: return it to the gods for a reward, which is enough to open your shop, or ascend to Olympus. **The object is a golden horseshoe nail** (Liam, Dec 13): the game's first finds are ordinary horseshoe nails, so ending on a glowing golden one brings it full circle. What your savings are for, if the reward pays for the shop, is open. A find you don't pull out is lost when the hoof is finished, but **it's scripted, so it can't be missed** (Liam, Dec 13; replaces "turns up again every few hooves"): finish the hoof with it still in and it lifts itself out. **Pulling it is a moment in the barn, not a card** (Liam, Dec 13): the nail comes to the middle of the screen, turning and shining, the barn behind blurs, the screen shakes, and a voice from the heavens says you've proven yourself the most worthy farrier and invites you to Olympus; then you choose. **The Olympus ending (proposed by Claude, Dec 13; Liam: keep the idea, tweak after play-testing):** you rise through the clouds to a marble temple, hammer the golden nail into a golden shoe, and the shoe rises into the night sky as a constellation, the Farrier (see the build plan). (This replaced an earlier pick, taking over Hollis' farm.) **Hollis doesn't need to be in each ending** (Liam, Dec 13). **The story along the way, a sketch (Liam, Dec 13):** Hollis talks to you at the start of each day. Day 1: he welcomes you to the farm and sets up the stakes: he knows you're only here until you've made enough to open the ice cream shop you always wanted. Then he gives you a little tutorial on the first shoe. Day 2: you've done such a great job with the horses that the local farmhands have started bringing their other animals by. Day 3: people are coming from far and wide, and you'll need a fresh set of tools for these jobs. Day 4: something funny along the same lines about the mythical creatures turning up. Still to decide: Hollis's exact words, and how he says them on screen.

*Idea, not decided:* if you open the ice cream shop instead, it could also be called "Hollis'" as a tribute to him, which would mean you don't name the shop yourself at the start.

## Core loop

Every hoof runs through the steps below. The demo briefly had two builds (**Main**, the latest approved version, and **Test**, which held work in progress); they have been merged back into one, so every hoof runs all five steps.

1. **Pull the old shoe.** Grab the shoe at either glowing heel with the pullers and peel it around toward the toe in one drag. The peeled part curls up off the wall, each nail holds for a moment and then pops out as you pull past it, and once the shoe is peeled all the way, it comes off and clanks into a bucket.
2. **Pick it clean.** Scrape the packed mud out layer by layer (below).
3. **Rag wipe.** At 95% clean you switch to a big rag, about as wide as the hoof, that pops into your hand where the pick was. You scrub the last of the dirt off yourself: each pass smears it thinner and paler, so it takes three or four back-and-forth passes to come clean. Any finds still buried pop out here.
4. **Trim the wall** with the nippers (below).
5. **Nail on a new shoe.** A fresh steel shoe drops onto the trimmed wall with six glowing nail spots; each nail takes three hammer hits to drive home (the Shoeing upgrades in the tool shed cut that to two, then one). The last nail finishes the hoof and pays out.

The hoof sole is a 3D surface packed with mud in layers. The player drags the hoof pick across it in slow, deliberate strokes, and each stroke takes off one layer of whatever it passes over. The model is the peeling knife in Potato Please.

| Layer | Look | Notes |
| --- | --- | --- |
| Dry crust | Grey-brown | Top layer on packed spots |
| Packed mud | Dark brown | Middle layer |
| Wet muck | Near black, straw bits | Bottom layer; finds are buried here |
| Sole | Tan | Clean, the goal |

- **Chunks:** scraped material builds into a clump on the pick and breaks off when you lift or it gets too big.
- **Too fast:** whipping the pick across skips over the surface and removes nothing.
- **Too deep:** only the tip of the pick cuts clean sole. Extra passes pare it paler, then pink as a warning, then raw. A real gouge makes the horse flinch and leaves a sore spot, which you spray, powder and bandage before the animal goes; the medicine comes out of that hoof's pay, down to $0 at worst (Liam, Dec 28; it was 15% off, floor 40%). The frog is more sensitive.
- **Neat trim:** a hoof finished with no gouge and little pink pays a small bonus.
- **Pay:** per hoof, scaled by horse tier and upgrades. A full horse (four hooves) pays a bonus. (There is no reputation stat.)

**Depth.** The sole is cupped like a real hoof: it falls away into deep grooves on either side of the frog, the frog rises out of them, and a cleft runs down its middle. The hoof wall stands above all of it, so as you scrape you sink lower relative to the rim.

**Trimming the wall.** Once the sole is clean, the tool switches to hoof nippers. The wall is overgrown and ragged, higher in some places than others. Click along the rim with the nippers, one snip per click (holding and dragging does nothing): each bite snips the wall down toward an even line just above the sole, crescent-shaped trimmings fly off, and the fresh cut shows pale against the weathered horn. One bite takes a whole stretch of wall straight down to the line, so a spot that looks trimmed really is trimmed and never needs a second pass, and the nippers are forgiving about exactly where you aim. You still have to trim the whole wall: the hoof isn't done until every bit is cut, and if you go a few seconds without a bite, the parts of the wall still left to trim start to glow (no text, just the glow) so slivers are easy to find. The starter nippers take a narrow bite (half the original width), and Wide nippers bring the bite up to the original starter width. After that, the electric trimmer ($250) lets you hold and glide around the wall instead of clicking, with a spinning disc, a motor hum, and horn dust flying. The hoof is done (and paid) when the rim is even all the way around.

**Tool shed.** Tools are bought at the tool shed in the barn (the clock stops while you shop), so the freezer stays about recipes. Each line is a ladder of tiers, and each tier looks different in your hand. Tools in your hand are drawn over the hoof so they never sink into it.

**How a ladder climbs (decided, Liam, Dec 1):** each tier is a *different* tool, not the same one made bigger: a real tool, then a better real tool, then an over-the-top machine at the top. The old "same but wider" tiers (wide pick, broad scraper, wide nippers) and the hoof plow are out. The pick line keeps **four** tiers: hoof pick, loop knife, hoof knife, then a **hoof grinder** (Liam, Dec 1: a Hoof Boss-style disc grinder with a wooden grip, which replaced a power drill with a wire wheel; a machine over a pressure washer; no brushes, they're thematically off; the loop knife before the hoof knife because it looks like it covers less). **The hand tools share wooden handles** (warm wood, two brass rivets, the steel tang showing along the underside), the starter pick included; the grinder is the machine, with the handle wood on its grip. The other lines have three.

| Line | Tier | Effect | Demo price | Full game price (act 1 shed) |
| --- | --- | --- | --- | --- |
| Pick | Hoof pick | Starter tool | – | – |
| Pick | Loop knife (a steel loop on a wooden handle) | Scrapes a wider path | $80 | $50 |
| Pick | Hoof knife (the farrier's curved blade, hooked tip) | Much wider path | $300 | $150 |
| Pick | Hoof grinder: a gritty spinning disc on a wooden grip (the machine) | Clears every layer in one wide sweep (the old plow's power), and can cut the sole like any pick (Liam, Jan 1); hold the button and its motor spins up, buzzes and shakes in your hand (Liam, Dec 4) | $900 | $1,100 |
| Trimming | Nippers | Click to snip | – | – |
| Trimming | Hoof rasp (replaces wide nippers) | Hold and file back and forth along the wall, a few strokes per stretch; a bit filed close to the line counts as done, so a sliver you can't see doesn't hold you up (Liam, Dec 4) | $90 | $60 |
| Trimming | Electric trimmer | Hold and glide around the wall; never hurts (Liam, Jan 1) | $250 | $700 |
| Hoof care | Hoof hardener | Sole takes one extra pass before it thins (the bare sole starts thin, so this matters early) | $120 | $50 |
| Hoof care | Tough hoof balm | Three extra passes | $350 | $120 |
| Shoeing | Rounding hammer (was "farrier's hammer": heavy, made for shaping shoes, clumsy at nails) | Three taps per nail | – | – |
| Shoeing | Driving hammer | Two taps per nail | $110 | $70 |
| Shoeing | Power nailer | One tap per nail | $400 | $400 |

The tweezers (the extraction tool) don't upgrade (Liam, Dec 1): one tool, all game.

**Three tool ladders, one per act (decided, details open).** Each act has its own set of upgradable tools, and you start over at the bottom when you reach a new group of creatures. That gives three runs of the build-up feeling instead of one: weak tools, then better, then great, three times over. **Recipes don't reset (decided):** the freezer's recipes are about your ice cream, not the animals, so they carry through all three acts. **Earlier animals still come in (decided):** they're mixed in with the new creatures, cleaned with your maxed tools from their own act, so they're a breather and a reminder of how good you've become. They get rarer as you take on more exotic ones. **Same lines, new look (decided):** every act's shed has the same tool lines as act 1 (pick, trimming, hoof care, shoeing; the tweezers don't upgrade), re-themed to fit its creatures, for example an ice chisel as act 2's pick or a golden pick in act 3. You learn the shed once, and each act clearly reads as starting over. **Act 2's tools fit the mess** (Liam, Dec 13): most work like their act 1 versions, but some upgrades are made for day 3's messes (ice, dry clay, wet mud, bog muck, the two-piece shoe). **Act 2's lineup** (Liam, Dec 13; ★ = made for a mess):
  - Pick: trail pick (start) → ★ ice chisel (wider; cracks ice in one pass) → ★ mud scraper (wider; wet mud comes off clean instead of smearing) → ★ steam plow (clears every layer like the hoof grinder; melts ice, softens dry clay and bog muck).
  - Trimming: field nippers (start) → draw rasp (like the hoof rasp) → angle grinder (like the electric trimmer).
  - Shoeing: rounding hammer (start) → sledge (two hits per nail) → ★ twin nailer (one hit per nail; sets both halves of the ox's two-piece shoe at once).
  - Prices are set with the balancing test once day 3's goal is known.

**Act 3's lineup** (Liam, Dec 13; same idea, bronze then silver then gold; ★ = made for a day 4 mess):
  - Pick: bronze pick (start) → ★ silver pick (wider; pops barnacles in one tap) → ★ golden scraper (wider; peels the unicorn's rainbow crust off in one sheet) → ★ trident (three prongs, the widest path, clears every layer, even the minotaur's extra stone-dust layers).
  - Trimming: bronze shears (start) → silver rasp (like the hoof rasp; it was shears until Dec 26) → lightning trimmer (like the electric trimmer, with a crackle).
  - Shoeing: bronze hammer (start) → silver hammer (two hits per nail) → Hammer of Hephaestus (one hit per nail; each nail glows hot, a hint of the gods before the golden nail).
  - The satyr's moss and the pegasus's grit and feathers are ordinary mess; the pegasus's twist is about working slowly. Prices come from the balancing test.

Risk: content fatigue. The 500th hoof needs new visuals, sounds, and hoof states to stay satisfying.

## Hoof finds

Finds are buried in the deepest mud. They start glinting once you're one layer away, and the next stroke pops them out to sell. Each hoof can hide up to two.

**Extraction tool (decided, details open):** in the full game, finds don't just pop out: you switch to an extraction tool to pull them out of the hoof. The same tool takes out the other special things stuck in hooves, like stones, burrs and barnacles. **Drag to tug (decided):** you grab the thing and drag; it resists and wiggles, then pops free, like the nails in the shoe peel. How you switch to the tool is still open.

| Tier | Examples | Value |
| --- | --- | --- |
| Junk | Pebbles, bottle caps, horseshoe nails | Pennies; keeps the drip going |
| Mid | Old coins, arrowheads, a lost earring | Solid bonus |
| Rare | Gold nugget, antique ring, gemstone, fossil tooth | Big payout |

- **Museum / collection log:** a shelf of finds. Completing a set grants a permanent multiplier, so rare finds matter beyond cash.
- **Find-rate upgrades:** a sifter or metal detector raises drop chances.

**Finds start uncommon and ordinary (Liam, Dec 9; approved):** a $300 ring on day 1's first hoof ended the day. Now a hoof holds at most one thing, 2 times in 5 (Liam: was 1 in 3; `FIND_CHANCE` in `data/full.gd`). Ordinary animals (the horses, donkey, goat and cow) only hold things you'd really find caught in a hoof: a horseshoe nail (55%), a bottle cap (30%) or an old coin (15%), the same on every animal and every day. The arrowhead, earring, ring and nugget are too exotic for now. Ice cream upgrades are to make finds more common or better later (to be designed; Honeycomb meanwhile raises the chance to 1 in 2). Prices are still to be talked through (stand-ins: nail $1, cap $2, coin $6). A first try that tiered finds by day and by animal, with the exotic ones on pricier animals, was turned down. The demo keeps its old prices and odds.

**Notes on finds and luck (not built yet):**

- Space out the rarity: rare finds should be genuinely rare at the start and get more common gradually as you buy luck upgrades, so each upgrade feels like a real step.
- A mix-in could raise the tier of what hooves can hold: early on you only find junk, then a recipe unlocks mid-tier finds, and a later one unlocks rare finds.
- Mix-ins could have upgrades of their own, so a recipe you already own can keep getting better (for example, a richer cookie dough with a bigger pay bonus).

## End of the day: the kitchen

**A short first day (Liam, Dec 26):** play-testers thought the first ice cream scene should come sooner, so the game is now **five days and four pints**. **Day 1** is only Quarter Horses, "because they are the OGs", and at **$50** (about 4 hooves) you go home by yourself to a **plain vanilla pint with no mix-ins**. The four days below follow as **days 2 to 5**, and the three mix-in pints come after days 2, 3 and 4. The day numbers from here on are the old ones.

**New direction (Liam, Dec 5): four days, three pints.** The timed shifts below are being replaced. The game is **four days**, each with its own animals, and there's no clock:

- **Day 1:** horses only: the Quarter Horse, then the pony, then the Clydesdale. The Draft Cross is dropped (Liam, Dec 9): it was only a slightly bigger Quarter Horse with nothing of its own, and the Clydesdale is the big horse.
- **Day 2:** the farm animals come in (donkey, goat, cow).
- **Day 3:** the far-flung ones: **all five** (Liam, Dec 13: "5 on day 3 is fine"; day 1 has three horses and day 2 three farm animals): reindeer, water buffalo, bison, moose and ox. The bison and buffalo both bring clay, told apart by how it behaves (Liam, Dec 13): **the bison's is dry**, baked hard prairie clay that cracks off in chunks, and **the buffalo's is wet**, paddy mud that smears and takes more passes to clear. **Order** (Liam, Dec 13), easiest to hardest: reindeer (small hooves, quick ice to chip out), bison, water buffalo, ox (the two-piece shoe), then the moose as the big, messy finale. The pay is open.
- **Day 4:** the mythical creatures, **all six** (Liam, Dec 13), easiest to hardest: centaur (a plain horse hoof, a familiar start), satyr or faun, pegasus, hippocampus, unicorn, then the minotaur as the finale. It leads into the ending.

**Reaching the day's money goal ends it** and sends you home to the kitchen. **Your money carries over,** so each day's goal is a higher total. You eat a pint after days 1, 2 and 3 (three pints in all), then wake up to the next day's creatures.

**The pint is where you upgrade:** each pint gives you **3 points** to spend on **3 mix-in lines with 3 levels each**, and each level is a perk for the rest of the run. The three perks are **more pay**, **rarer, better finds** and **a tougher hoof** (slips hurt the sole less; this takes over from the tool shed's Hoof care line, hardener and balm).

**The mix-in lines** (Liam, Dec 13): each line is a *kind* of mix-in, and each level swaps in a better one, so the pint visibly gets fancier. Levels 1 and 2 are ordinary mix-ins; only level 3 is ranch-themed.

| Line | Perk | Level 1 | Level 2 | Level 3 (themed) |
|---|---|---|---|---|
| **Swirl** (a ribbon through the pint) | More pay | Chocolate | Caramel | Salt lick caramel (sea-salt caramel) |
| **Crunch** (hard chunks) | Tougher hoof | Peanut brittle | Honeycomb | Horseshoe toffee (toffee pieces shaped like horseshoes) |
| **Special** (soft pieces) | Better finds | Cookie dough | Marshmallows | Mud pie brownies (gooey dark brownie chunks) |

A finished pint might read "Salt Lick Caramel, Horseshoe Toffee & Mud Pie Brownies". **Perks matched by feel** (Liam, Dec 13): golden swirls for pay, hard crunch for a harder hoof, a surprise chunk for a surprise in the hoof. (Turned down: the old pairings, cookie dough for pay and honeycomb for finds, and matching by the level 3 theme.) **Numbers** (Liam, Dec 13; stand-ins until the balancing page): **swirl** pay +25%, +75%, +200% (each level replaces the last; big on purpose, so it feels like a real boost worth getting); **crunch** +1, +2, +3 layers of sole before a slip hurts (the old hardener gave +1, the balm +3); **special** doesn't make finds more common (they stay 2 in 5), it makes them **better**: each level raises the quality of what turns up. **Find tiers** (Liam, Dec 13): each special level brings in a better tier, and **older junk fades** (the newest tier becomes the commonest find; turned down: junk staying as common, or disappearing). Two finds per tier (Liam, Dec 13): the old coin moves up from junk to small finds, and a **locket** joins the keepsakes (Liam: small enough to get jammed in a hoof). Prices are set so each level's average find stays about $2, $7, $17 and $42. Within a tier the two finds are equally likely. Stand-ins:

| Tier | Finds | Tier average |
|---|---|---|
| Junk | Horseshoe nail $1, bottle cap $3 | $2 |
| Small finds | Old coin $8, arrowhead $16 | $12 |
| Keepsakes | Lost earring $20, locket $32 | $26 |
| Treasure | Antique ring $50, gold nugget $80 | $65 |

| Special level | Junk | Small finds | Keepsakes | Treasure | Average find |
|---|---|---|---|---|---|
| None | 100% | | | | $2 |
| Cookie dough | 50% | 50% | | | $7 |
| Marshmallows | 20% | 30% | 50% | | $17 |
| Mud pie brownies | 5% | 15% | 30% | 50% | $42 |

Brownies make the older finds very rare (Liam).

**Choosing** (Liam, Dec 13): the freezer door holds three bins, one per line; each bin's card shows the next mix-in, what it does and dots for the levels you have, and you tap a bin to spend a point. Chosen over three cards in the middle of the screen and a recipe card at the side.

Three pints of 3 points is 9 points, exactly enough for every level, so everyone ends up with everything; **the choice is the order** (Liam, Dec 5: that's fine). Going all in on pay after day 1 earns more for three days; toughness first means fewer costly slips early. **Dropped:** the caramel swirl (neat-trim bonus ×3) and marshmallow horseshoes (full-horse bonus ×1.5) upgrades, and buying recipes with money.

**The tool shed starts over only after day 2** (Liam, Dec 5): days 1 and 2 share act 1's shed, day 3 gets act 2's and day 4 act 3's, so the build-up from weak tools to great ones still happens three times.

**Day 1 is a short tutorial day** (Liam, Dec 5): just long enough to buy the first upgrade in the pick line (the loop knife) and the trimming line (the hoof rasp). **Reaching the goal unlocks heading home** (Liam, Dec 5): from then on you can go home when you like, or keep working. **The goal counts money earned that day,** not money in your pocket, so buying tools never sets you back. **The day number and the clock go** from the screen once this is built (Liam, Dec 5).

**Animals arrive by chance through the day** (Liam, Dec 5), replacing the hoof-count unlocks and the next-animal card (which goes). Each day starts with its most basic animal at 100%. With every hoof you finish, the next animal up gets a little likelier, by a growing step (1%, then 2%, 4%, 7%...), and once it's fairly common (about 15%) the one after it starts at a tiny chance. Older animals fade on their own: by about hoof 30 the basic one is down to 1 in 10. Faster tools mean more hooves a day, so you get further along. The first time each animal comes in, the sunburst badge still announces it. **A guarantee:** if an animal still hasn't come by its set hoof, it's next through the door; before that it's pure chance (first a loose one, Liam: "keep it pretty loose"; set deadlines since Dec 9, below). The exact steps, and how fast each day climbs (day 1 is short, so it mostly shows the first two), get tuned on the balancing page.

**Faster climb, bigger day 1** (Liam, Dec 9: he finished day 1 without meeting a new horse; $120 was only about 7 hooves): day 1's goal is $300 (about 18 hooves), and every step is 4 times bigger (`CLIMB` in `game.gd`), so a new animal comes about every 8 hooves: on a typical day the 2nd at hoof 8, the 3rd at 16, the 4th at 24 (2,000 pretend days, `--test-arrivals`). **Every hoof is its own animal** (Liam, Dec 9: four hooves in a row from the same animal stank): after each hoof the next animal is rolled (pure chance, so the same kind can come twice running) and the foot is random. The full-horse bonus is dropped, not folded into pay (Liam's pick), so day 1's $300 now takes about 19 hooves. With a roll every hoof the climb is slowed to keep the same rhythm (`CLIMB` 0.85): on a typical day the 2nd animal comes around hoof 8, the 3rd around 15; the pony always comes on day 1 and the Clydesdale on about 8 days in 10. The table below is at the new speed. The demo keeps four feet per animal and the bonus. **The guarantee is now set deadlines** (Liam, Dec 9: closer than the loose one he'd pictured): each of the day's new animals comes in by a set hoof at the latest (`GUARANTEE_BY` in `data/full.gd`): day 1 the pony by 12 and the Clydesdale by 24; day 2 the donkey by 12, the goat by 20, the cow by 24.

| After hoof | Basic | 2nd | 3rd | 4th |
|---|---|---|---|---|
| 0 | 100% | 0% | 0% | 0% |
| 1 | 99% | 1% | 0% | 0% |
| 2 | 98% | 2% | 0% | 0% |
| 5 | 89% | 11% | 0% | 0% |
| 10 | 64% | 30% | 6% | 0% |
| 15 | 42% | 42% | 16% | 0% |
| 20 | 26% | 47% | 23% | 3% |
| 30 | 12% | 46% | 30% | 12% |

Still open: each later day's goal; what happens to the evening and morning cards and stable hands (designed to earn overnight); the pacing table below (built on about 25 days); saving as you go instead of each morning. Until it's built, the game still runs on the timed shifts described here.

Play runs in shifts on a clock (9 AM to 5 PM). When the clock runs out you finish the hoof you're on, and no new one comes in. There is no stamina: the pint is the end-of-day ritual, and the freezer is where upgrades are bought. Stable hands keep earning while you're away. Money is a single cash value in dollars, and the evening card sums up the day (hooves cleaned, finds, what you made).

1. Click the freezer to open it. The inside of the door holds the upgrade bins.
2. Tap the pint. It slides to center screen, label forward. Drag sideways to turn it and see the whole carton. Long shop names and flavor names stack onto extra lines rather than shrinking, and the carton carries no other text.
3. Drag up on the lid to pop it off. The pint tips toward you so you can see down into it.
4. Eat it in a handful of big scoops: press, drag, lift. The pint eats in three layers: a scoop only digs down one layer from where the spoon goes in, leaving a flat shelf, so you work down through the top, the middle, and the bottom. Where you reach the bottom, the empty carton shows through. Once only the last crumbs are left (about 2.5% of the pint), the rest melts away and the pint is done, so you get to scoop nearly all of it yourself.
5. When the pint is empty, the lid snaps back on (turned so its lettering reads upright) and holds for a beat so you can read it, then the carton is tossed into the pedal trash can beside the fridge.

Ribbons and mix-ins run all the way through the pint, so they turn up as you dig. Each mix-in has its own texture: honeycomb is a blocky amber shard with a cell pattern, cookie dough is a soft lumpy glob studded with chips, and marshmallow horseshoes are little white or pink U shapes. Scooping into one plays a crunch or squish, with no text pop-up.

The freezer door sells recipes only. Each bin's price is red if you can't afford it yet, black if you can, and a green "Owned" once it's yours:

| Recipe | Effect | Demo price | Full game price |
| --- | --- | --- | --- |
| Cookie dough | Pay +15% per hoof | $60 | $60 |
| Caramel swirl | Neat-trim bonus ×3 | $120 | $150 |
| Honeycomb | Better find luck | $200 | $400 |
| Marshmallow horseshoes | Full-horse bonus ×1.5 | $150 | $500 |

**Themed mix-ins (ideas, not built).** Mix-ins could lean into the ranch so your recipe feels like it came from the barn (marshmallow horseshoes are already in the demo):

- **Sugar cubes:** the classic horse treat, as crunchy sugar bits.
- **Apple & carrot:** cinnamon apple pieces or carrot cake chunks, both things horses love.
- **Oat feed clusters:** honey-oat granola clusters, like a scoop of feed.
- **Hay bale crunch:** golden toffee brittle shards.
- **Mud pie ripple:** a fudge swirl named for the job.
- **Salt lick caramel:** a sea-salt caramel ribbon.
- **Horseshoe nail sprinkles:** silver dragées.

## Idle layer, horses and prestige

- **Automation:** hire stable hands and farriers who clean hooves on their own.
- **Expansion:** more stalls, then barns, then a racetrack or ranch.
- **Horse tiers:** pony, then standard horse, then draft horse, then Clydesdale with huge feathered hooves. Bigger hooves pay more and take longer.
- **Prestige:** sell the ranch and restart with a permanent pay multiplier.

**Note (not built yet): new animals as you progress.** The animals coming through should change as you advance and upgrade. Start on plain, unglamorous horses and work up to more adventurous hooves: goats, moose, bison, and finally human feet. Each new animal is a reward for progressing and a reason to keep going. **Decided:** new animals arrive because of your skill: word spreads as you clean hooves well, which fits the story of people coming from far and wide. **Every hoof you finish counts** toward word spreading, slips or not, so you always move forward. (Human feet are out.)

**Animals by act (decided in outline; order within each act, prices and pay still open).** Each new animal should change something you *do* (what's in the hoof, shoes or no shoes, one hoof or two halves), so it feels like new content rather than a bigger number.

- **Act 1, close to home:** ponies, horses, draft horses and Clydesdales (feathered hooves to work around); donkeys and mules (small upright hooves packed with dry grit); goats (cloven, so two small halves; never shod, so no shoe steps; overgrown edges fold over the sole); cows (cloven, unshod; cow hoof trimming is one of the biggest "satisfying" video genres).
- **Act 2, from far and wide:** reindeer (snow and ice you chip out), water buffalo (sticky rice-paddy clay that clings to the pick), bison (prairie clay with burrs and stones), moose (huge hooves full of bog muck and pond weed), oxen (shod, with a two-piece shoe, one piece per half).
- **Act 3, fantastical:** unicorns, pegasi, centaurs (cleaned just like regular horses, to keep some plain cleans in the mix), satyrs and fauns, minotaurs, hippocampi. Each gets its own twist based on what it is (ideas below, not decided). Mythical creatures seeking you out also raises the stakes of the final choice.
  - *Act 3 twists:*
    - **Unicorn (agreed):** a glittery rainbow crust that sparkles as it comes off; finds are gemstones.
    - **Pegasus (agreed):** lands on rooftops, so the hooves hold shingle grit and stray feathers; it flutters its wings when you work too fast.
    - **Satyr or faun (agreed, without the music):** small cloven hooves full of forest moss, mushrooms and vine.
    - **Minotaur (agreed):** huge cloven bull hooves caked in labyrinth stone dust, with extra layers to dig through; gruff, so a gouge is scary.
    - **Hippocampus (agreed):** ordinary hooves (no webbing) with barnacles to pop off and seaweed and sand caught in them; finds are pearls.
- **Unlock moment (decided):** the first time a new animal comes in, it gets a "wow" arrival: you see it come in, with a spinning yellow sunburst of rays behind it showing it off (like the reveal when you unlock something new in other games).
- **Field guide (wanted, details open):** a glossary of every animal and breed you've met, each with a short cute or funny description. It also holds the finds you've pulled out of hooves, with descriptions, so it doubles as the collection log.

## Mentor character

An original folksy old-cowboy mentor who talks the player through the game. He is inspired by the archetype, not modeled on any real person's name, likeness, or catchphrases.

- **Name (decided):** Hollis. He owns Hollis' Horse Farm, took you in as a young farmhand, and gives you work.
- **Look:** sun-cracked face, sweat-stained hat, toothpick, a squint that opens wide on rare finds
- **Voice:** short, dry one-liners, e.g. "That ain't dirt, son, that's history." / "Clydesdale. Bring a shovel." / on cookie dough: "Man after my own heart."
- **Role:** runs the tutorial, then speaks less as you level up. He reacts to rare finds and mix-in choices, drops lore about horses he's known, and hints at rare items.

Hollis teaches, then hushes (Liam, Dec 26): he explains each new thing the first time it comes up, and after that he only speaks when something is new. His speech bubble fades after a few seconds so it never sits over the hoof.

## The ending: opening day

Opening the shop is one of two endings (see **Story arc** above; the other ending isn't designed yet). Once your savings reach the goal, the night after your pint offers "Open \[your shop\]".

1. A title card: opening day.
2. The camera starts on the street, looking up at your shop's sign over a brick storefront with a striped awning. The bell rings, the door swings open, and the camera glides inside and around behind the counter.
3. A family walks in: a kid and two parents. The kid peeks over the counter and asks for a cone of your flavor.
4. You scoop from your flavor's tub in the dipping case with the same press, drag, lift scoop as the nightly pint, and the scoop lands on a cone.
5. You hand the cone over. The kid bounces, sparkles fly, a parent congratulates you, and Hollis says he's proud of you.
6. An end card: "\[Your shop\] is open."

**Character art target:** Metal Gear Solid 2-level humanoids: realistic proportions, jointed limbs with hands and fingers, shaped heads with real noses and ears, painted faces with expressions (eyes that blink, a grin when happy), and clothing details like collars, buttons, belts, denim seams, and sneakers. The demo's customers are built from simple shapes in code as a stand-in. The Godot version needs modeled, rigged, and textured character assets (made in Blender or bought as a low-poly pack) to actually hit that bar.

## Pacing: a 4–5 hour game

**Replaced again (Liam, Dec 26): about 2 and a half hours**, because play-testers were taking longer than planned. Five days of about 5, 21, 32, 41 and 45 minutes, with goals of $50, $500, $3,000, $10,500 and $28,000, and the last day's tools at half price. It should still stay over 2 hours, because of Steam's refunds.

**Replaced (Liam, Dec 13): the target is now about 3 hours** for the four days. **The days grow longer** (Liam, Dec 13): about 20, 40, 55 and 65 minutes, so each day feels bigger than the last and day 4 is the finale. **It must stay well over 2 hours** (Liam): Steam refunds games played under 2 hours, and nobody should be able to finish it and get their money back. The day goals get tuned to these times with the balancing test (`-- --balance`, below).

**First balancing run (Dec 13; hoof times are guesses, about 70 s for a first Quarter Horse hoof):** with today's goals ($300, $600), day 1 takes about 18 minutes but day 2 only 8 to 15, and nobody buys every act 1 tool. To hit 20 and 40 minutes, day 1's goal would be about $350 and day 2's about $2,350 (one point in each mix-in) — but the first pint's choice swings day 2 hugely: all three points on swirl (pay ×3 straight away) makes the same day 2 take 22 minutes instead of 40. **Fixed (Liam, Dec 13: "Fix! Use your judgment"):** the themed level 3 mix-ins open with the second pint (`MIX_CAP` in `data/full.gd`), so the first pint reaches level 2 at most and pay can't be ×3 on day 2. Now the first pint's choice moves day 2 between about 34 and 41 minutes. **Goals are $500 and $2,500** (Liam, Dec 13: round numbers near the test's $350 and $2,350); with the guessed hoof times, day 1 takes about 26 minutes and day 2 about 34 to 41. Days 3 and 4's goals ($6,000, $12,000) are stand-ins until their animals exist. The freezer bin shows a locked level greyed out, with "Opens with the next pint". The old 25-day plan below is kept as a record.

The target is a game you can beat in 4 to 5 hours. A day is about 10.5 real minutes (a 9-minute shift plus the evening), so the game runs about 25 days. Each act starts over with a new tool shed, so the build-up happens three times: every act opens with slow hooves on weak tools and ends fast.

| Act | Days | Real time | Seconds per hoof (start → end of act) | Hooves per shift (start → end) | Hooves in act | Pay per hoof (new animals) | Earned in act |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1: Close to home | 1–7 | \~1.2 h | 75 → 35 | 6 → 14 | \~70 | $12 → $30 | \~$1,500 |
| 2: Far and wide | 8–16 | \~1.6 h | 75 → 35 | 8 → 15 | \~110 | $45 → $100 | \~$8,500 |
| 3: Fantastical | 17–25 | \~1.6 h | 80 → 35 | 8 → 15 | \~120 | $120 → $320 | \~$27,500 |

**The rules behind the numbers:**

- **A new act is always a raise.** Each act's first animal pays about 1.5× the last act's best, so even with weak new tools you earn more per hoof than before. That's what keeps the reset from feeling like a punishment.
- **Old animals are the breather.** They're cleaned with that act's maxed tools in about 30 seconds, so early in a new act they pad out your shift (hooves per shift starts at 8, not 6) while the new creatures are slow.
- **Something to buy about every day.** Tool prices within an act are spaced so a new tier is affordable roughly once a shift, and the first tier of a new act's shed is affordable within its first day.
- **Each act's shed costs about 75% of what the act earns,** so buying everything is possible but takes the whole act; the rest goes to recipes, stable hands and the shop.
- **Tools set the length, not the hoof count.** The end comes after a set number of hooves (about 300), so a player who keeps their tools up to date gets there around day 23 (about 4 hours), and one who lags on upgrades around day 28 (about 5 hours).

**What it all costs (full game):**

| | Act 1 | Act 2 | Act 3 | Total |
| --- | --- | --- | --- | --- |
| Tool shed (every tier) | $1,300 | $5,000 | $15,000 | $21,300 |
| Recipes (they don't reset) | $210 (cookie dough, caramel) | $900 (honeycomb, marshmallow) | | $1,110 |
| Stable hands | | $300 and $1,500 | $4,000 | $5,800 |
| **Spent** | | | | **\~$28,000** |
| **Earned** (hooves, finds, stable hands) | \~$1,500 | \~$8,500 | \~$27,500 | **\~$37,500** |

Buying everything fits in a full run, with money to spare. The shop isn't bought with savings: it's paid for by the gods' reward in the final scripted moment. Stable hands earn about $60, $250 and $700 a day.

## Ideas for later

- **Art on the back of the pint:** the carton's back should have its own art (not built yet), so turning the pint in your hand rewards a look.

- **Mending boo-boos** (Liam, Dec 26): built Dec 28, see "Too deep" above.

**After the ending (ideas, not built):**

- **Free play:** once you've opened the shop, play any day with whichever tools you like, picked from everything you've unlocked.
- **Challenge mode:** replay the whole game with a restriction, for example no tool upgrades, the starter pick only, no recipes, or a short shift clock.

**Achievements (Liam's list, Jan 1; not built).** Names are stand-ins unless Liam wrote them:

| Name | How you get it |
| --- | --- |
| First Day on the Job, Back in the Saddle, Word Gets Around, Far and Wide, The Stuff of Legends | Finish day 1, 2, 3, 4, 5 |
| Gentle Hands | Finish a hoof without hurting it |
| Working for Free | Finish a hoof that pays $0 |
| Carrot and No Stick | Feed an animal a carrot |
| Perfect Ten | Get a horse to level 10 |
| Old Faithful | Finish a hoof with an old tool (still to decide: one old tool, or all of them) |
| Grand Opening | Open the ice cream shop |
| Hammer of the Gods | Ascend to Olympus |
| One of Each | Finish a hoof from all 17 kinds of animal |
| Room Service | Feed a carrot to all 17 kinds of animal |
| Who Needs These? (Liam) | Finish a minotaur with the first tier tools |
| Sloppy Work (Liam) | Hurt an animal with the electric grinder |
| Speedy and Steady (Liam) | Finish a hoof in under 10 seconds (subject to change) |
| Cool's Gold (Liam) | Find each type of treasure (maybe) |
| (no name yet) | Buy every tool upgrade in the shop |
| Ferried Treasure (Liam) | Find a piece of treasure |

Turned down: feeding a horse carrots until it throws up. Not picked yet (Claude's): 10 hooves in a row without hurting one, finish all four pints, finish a day without buying a tool. Older ideas: a ladder of hooves cleaned (10, 100, 500), beating each challenge mode.

## Godot build plan

This gets built in Godot after the current game ships. Prototype the feel first, then layer on systems.

**Front end.** The game opens on the Lagan Studios splash (the refined tower buoy: white on black in dark mode, black on white in light mode, matching the device), which you can tap to skip, then the title screen. Esc, or the Menu button in the top right, pauses the game and offers Resume, Sound on/off and Main menu. The screen stays sparse: the top left shows only the game's name (so it's always on screen) and your savings; the clock card (day, time, when the shift ends) shows during the workday and is hidden at home; and the barn's progress bar shows just Clean or Trim with a percentage. At home there's no pint meter and Hollis stays quiet. The cards between the barn and the kitchen show only the day, Evening or Morning, and what you made. The shift ends with a farm bell and Hollis saying "That's the bell."

1. Layered hoof sole as a height field: one layer per stroke, the chunk on the pick, a sound per layer. Test whether it's fun for 2 minutes alone.
2. Over-scrape rules (tip-only paring, pink warning, flinch and pay penalty), the rag wipe, the wall trim with nippers, and pulling and nailing shoes.
3. Coins, tool upgrades, horse tiers and full-horse payouts.
4. Buried finds and the museum shelf.
5. Shift clock, the kitchen freezer, and the pint as a volume you dig out.
6. Idle stable hands, expansion, mentor dialogue, prestige, and save/load.

**Platform (decided):** PC first (Steam), mobile maybe later. Mouse controls, a desktop screen layout, and Godot's Forward+ graphics mode. Switching to the Mobile mode later is a single project setting.

**Open questions**

- Art style: realistic. Painted 2D or real 3D in Godot?
- Final name for the game and the mentor.

**To do (Liam): sounds.** The sound effects need a full pass. The hoof scraping sound works well; the metal sounds (the shoe clank, nail taps) and several others still sound thin or squeaky.
