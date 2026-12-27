# Hoofin' It – Progression Brief (handoff)

Dec 12, 2026. A one-page summary of how the full game's progression works **now**, for a model picking up the work. Where this disagrees with older docs, this wins; the house rules in `CLAUDE.md` still apply (design decisions go to Liam, one idea at a time, Liam play-tests each piece).

**Dec 26: this page is behind.** The game is now five days (a short $50 first day with a plain pint, then the four days below, each one later) and about 2 and a half hours long. See [project-notes.md](project-notes.md).

## Read with care: what's out of date

- **`docs/ladder-draft.md`** is the old 25-day, three-act plan: animals unlocked by hoof count, the wide pick / broad scraper / hoof plow, recipes bought with money, stable hands. Its **animal lists and act 2/3 tool themes** are still useful raw material; its arrival thresholds, act 1 tools, day numbers and prices are not.
- **The design doc's "Pacing: a 4–5 hour game"** section (25 days, 10.5-minute days, ~$37,500 earned) and its **recipe table** (cookie dough, caramel, honeycomb, marshmallow for money) are replaced by the four-day plan below.
- The design doc's line "until it's built, the game still runs on the timed shifts" is stale: the full game has no clock now. Its Core loop still mentions a full-horse bonus; that's gone.
- **`docs/build-plan.md`**'s "Where things stand (Dec 5)" is behind; the "Next, in order" list is still the right order.

## How it works now (decided by Liam, built in the full game)

| What | Now | Where in the code |
|---|---|---|
| Shape | **Four days, no clock.** Day 1 horses, day 2 farm animals, day 3 far-flung animals, day 4 mythical, then the ending | `data/full.gd` `DAY_ANIMALS` |
| Ending a day | Reach the day's goal (money **earned that day**), then Head home appears, glowing; you can keep working. Money carries over. A run starts with $0 | `DAY_GOALS` = 300, 600, 1,500, 3,000 (only day 1 is tuned); `Game.goal_reached()` |
| Animals | Every hoof is its own animal, rolled by chance; the foot is random. The day's first animal starts at 100%, each next one up gets likelier with every hoof (`CLIMB` 0.85: about one new animal every 8 hooves). The first arrival of each kind gets the sunburst badge | `game.gd` `arrival_shares()`, `pick_next_animal()` |
| Deadlines | Each new animal comes by a set hoof at the latest: day 1 pony 12, Clydesdale 24; day 2 donkey 12, goat 20, cow 24 | `GUARANTEE_BY` |
| Day 1 / 2 animals and pay per hoof | Quarter Horse $12, pony $10, Clydesdale $30; donkey $14, goat $16, cow $25. The Draft Cross is cut. No full-horse bonus | `ANIMALS` |
| Animal levels (**built, waiting for Liam's play-test**) | Each kind levels up from hooves finished on it this run: after 3, then 4 more, 5 more…; each level is +10% of its pay. A card bottom left shows it | `LEVEL_FIRST`, `LEVEL_PAY`, `Game.level()` |
| Finds | At most one thing per hoof, 2 times in 5: nail 55% ($1), bottle cap 30% ($2), old coin 15% ($6). Stand-in prices. The rarer finds exist in the data but are switched off | `FINDS`, `FIND_CHANCE`, `FIND_MIX` |
| Tool shed | Act 1's shed, shared by days 1 and 2: pick (hoof pick → loop knife $50 → hoof knife $150 → hoof grinder $300), trimming (nippers → hoof rasp $60 → electric trimmer $180), shoeing (rounding hammer → driving hammer $70 → power nailer $160), hoof care (hardener $50, balm $120). It **starts over after day 2** (day 3 gets act 2's shed, day 4 act 3's). Day 1 should be just long enough to buy the loop knife and the rasp | `TOOLS` |
| The pint (**decided, not built**) | After days 1, 2 and 3 you eat a pint and get 3 points for 3 mix-ins × 3 levels: cookie dough (pay), honeycomb (finds), a third unnamed one (a tougher hoof, taking over the shed's Hoof care line). 9 points, 9 levels: the choice is the order. Buying recipes with money, caramel and marshmallow are dropped. The game still has the old recipe shop until this is built | `scripts/kitchen/*` |
| Ending | A scripted find from the gods in an ordinary hoof; if you leave it, it comes back every few hooves. Return it for a reward that pays for the shop, or ascend to Olympus. Both are equally right | not built |

## Open questions for Liam (ask one at a time; don't decide them)

**Contradictions in the docs to settle first**
1. ~~What triggers the ending~~ **Settled (Liam, Dec 13): the end of day 4.** (Was "after about 300 hooves".) Still open: when on day 4 the object from the gods turns up.
2. **Length: settled (Liam, Dec 13): about 3 hours** for the whole game. The days grow longer, about 20, 40, 55 and 65 minutes, and it must stay well over 2 hours because of Steam's 2-hour refund window (Liam, Dec 13). Still open: the day goals that hit those times (balancing page).

**Days 3 and 4**
3. Which animals, in what order, with what deadlines and pay? Is the ox still in day 3? Which mythical creatures, out of centaur, satyr/faun, unicorn, pegasus, hippocampus and minotaur?
4. Do earlier days' animals still turn up later (the old rule: yes, but rarer)?
5. The day 3–4 goals (stand-ins today; days 1 and 2 are $500 and $2,500, Liam, Dec 13).

**Money and upgrades**
6. What is money for, now that recipes aren't bought and the gods' reward pays for the shop? Only tools? Then the act 2 and 3 sheds' tools and prices, given you have one day each to buy them.
7. Stable hands: keep (and redesign) or drop?
8. ~~The pint~~ settled Dec 13 (design doc): lines, perks, numbers, find tiers, and the freezer-bin look.

**Smaller ones**
9. Animal levels: a cap? Anything besides pay? (The extra pay shortens the days.)
10. Finds over time: when the rarer finds come in (by day, by animal, or through honeycomb levels), and their prices.
11. What the title's Continue shows; Hollis's lines for each day; the object from the gods; both endings' content.

## Suggested next steps (from the build plan)

1. The pint's mix-in points (needs questions 8).
2. The tool shed starting over after day 2, and Hoof care moving to the kitchen.
3. A balancing page that simulates the four days with the real numbers (needs questions 1, 2, 5, 6).
4. Days 3 and 4: animals, materials, sheds, legs (needs questions 3, 4, 6).
5. Story and endings, sound, shipping, then the field guide last.
