# Making ice cream: ideas to talk through

**Turned down (Liam, Dec 30): "I don't like any of those ice cream scenes. I'll come up with others later."** Kept only as a record.

Nothing is built. Pictures: [the nightly scene](ice-cream-nightly.png) and [the shop ending](ice-cream-shop-ending.png).

**From the code**
- There are four pint nights, after days 1 to 4. Day 5 ends with the golden nail, so its "pint" is the shop's tub.
- Night 1 is plain vanilla. Nights 2, 3 and 4 give 3 points each. Spent in full, that buys everything by night 4.
- The balancing test allows 120 seconds for an evening, itself a guess.
- The spray, powder and bandage only appear if you hurt an animal, so some players never use them.

**My guesses:** every time below; some lean on the balancing test's guesses.

**My assumption:** you choose mix-ins at the freezer, make the ice cream, then eat the pint as now. At 30 seconds a night, that adds about 2 minutes to the whole game.

## A. The nightly scene

### A1. The electric bucket (25 to 30 s) (Claude's recommendation)
It borrows many barn steps in half a minute, and they change as your recipe grows.

| Step | Your hand | Borrowed from | Secs |
|---|---|---|---|
| Crack the ice (night 1 only) | tap | `phases/shoe_on.gd` | 5 |
| Shake on salt | click | `phases/mend.gd` powder | 3 |
| Mix-ins: hammer the crunch, drop in the special, pour the swirl | tap, click, hold | `shoe_on.gd`, `mend.gd` | up to 9 |
| Run the motor | hold; it hums and strains | `phases/trim.gd` electric | 8 |
| Tug the paddle out | drag | `barn/tweezers.gd` | 4 |
| Scrape it into the pint | drag | `barn.gd` picking | 5 |

- **Day 1 to 5:** night 1 is ice, salt and motor. After that the bucket is already iced, and mix-ins take that step's place, all three by night 4.
- **Mix-ins:** you only do the steps for kinds you've bought.
- **Not a chore because:** the longest step is just holding a button.

### A2. The hand crank (20 to 25 s)
The calmest: one round motion.

| Step | Your hand | Borrowed from | Secs |
|---|---|---|---|
| Pour the cream | hold | `mend.gd` spray | 3 |
| Turn the crank, heavier as it freezes | circles | `trim.gd` electric, gliding round the wall | 10 |
| Drop mix-ins in as you turn | click | `mend.gd` powder | up to 6 |
| Scrape it into the pint | drag | `barn.gd` picking | 5 |

- **Day 1 to 5:** night 1 is only cream and cranking. Later, swirl draws a ribbon under the lid, crunch makes the crank knock, and special makes it heavy.
- **Mix-ins:** one drop for each kind you've bought.
- **Not a chore because:** it's the shortest, and a rest. The catch: fewest barn steps, and circling can tire a wrist.

### A3. The cold slab (20 to 30 s)
Closest to the horseshoe steps: the ice cream lies flat like a hoof. The maker churned while you worked.

| Step | Your hand | Borrowed from | Secs |
|---|---|---|---|
| Lift the can out | drag | `barn/tweezers.gd` | 4 |
| Hammer in crunch and special, six spots | tap | `shoe_on.gd` | 5 |
| Pour the swirl | hold | `mend.gd` spray | 3 |
| File the edge neat | back and forth | `trim.gd` rasp | 6 |
| Scrape it up in curls | drag | `barn.gd` picking | 6 |
| Wrap the label round | drag | `mend.gd` bandage | 4 |

- **Day 1 to 5:** night 1 skips the hammer and the pour. Each new kind then adds its bits to the slab.
- **Mix-ins:** you see every piece go in.
- **Not a chore because:** each step is one quick go. The catch: it may feel like one more hoof, and the maker is barely used.

## B. The shop ending

Both use nine mechanics: peel, pick, pull, wipe, trim, nail, spray, powder, bandage. You play it once, so nothing changes by day. Your tub shows every mix-in you chose. The ending has no tips, so each step must be clear by looking.

### B1. Three orders (about 70 s; about 37 hands-on)

| Step | Your hand | Borrowed from | Secs |
|---|---|---|---|
| Dad's sundae: hammer toffee, pour caramel | tap, hold | `shoe_on.gd`, `mend.gd` | 8 |
| Mom's ice cream sandwich: file it smooth, wrap it in paper | back and forth, drag | `trim.gd`, `mend.gd` | 10 |
| Kid's cone: peel the tub's lid, pull a cone off the stack, scoop, shake sprinkles | drag, drag, drag, click | `phases/shoe_off.gd`, `barn/tweezers.gd`, `kitchen/scooper.gd`, `mend.gd` | 14 |
| Wipe the counter while they eat | rub | `phases/rag.gd` | 5 |

- **Good:** the kid's cone hand-over stays.
- **Catch:** three separate dishes to model.

### B2. One horseshoe sundae (about 60 s; about 44 hands-on)

| Step | Your hand | Borrowed from | Secs |
|---|---|---|---|
| Take your tools from a tray | click | `ending/olympus_sky.gd` | 4 |
| Peel the lid, scoop three times | drag | `shoe_off.gd`, `scooper.gd` | 13 |
| Tug a horseshoe wafer from a jar, file it | drag, back and forth | `tweezers.gd`, `trim.gd` | 9 |
| Tap six cherries into its nail holes | tap | `shoe_on.gd` | 5 |
| Pour sauce, shake sprinkles, tie a napkin round | hold, click, drag | `mend.gd` | 9 |
| Wipe the rim; the family digs in | rub | `rag.gd` | 4 |

- **Good:** it matches Olympus: tools from a table, one thing built, six cherries for six stars.
- **Catch:** it replaces the kid's cone hand-over.

## Questions for Liam

1. Should the nightly scene be a small job (A1), a rest (A2) or more hoof-style work (A3)?
2. Can you do it badly, or does it always turn out well?
3. Can you skip it? Today "Go to bed" skips the pint on every night but the first.
4. Which maker does this farmhand own: the electric bucket, the hand crank, or one and later the other?
5. In the shop, must the kid's cone stay the big moment?
