# Hoofin' It – Character Style Notes (PS1/PS2-era people)

Research for redoing the people in the shop ending (the kid, mom and dad), written Dec 13–14
overnight while Liam slept. Liam's words: the people "look pretty awful and not up to the PS1/PS2
character modeling I was hoping for", with **Jak and Daxter: The Precursor Legacy** (PS2, 2001) as
the touchstone.

We're borrowing the **craft** of that era (how artists got appealing people out of very few
triangles and small textures), not its characters. The family stays our own.

## A few words first

- **Polygon / triangle**: the flat pieces a 3D model is made of, like the panels of a football.
  "Low poly" means few, big panels. Games count triangles ("tris"); a four-sided panel is two.
- **Texture**: a picture wrapped round a model, like the paper label on a tin can. A **painted
  texture** is one an artist painted by hand, often with the light and shadow painted right in.
- **Vertex colour**: instead of a picture, each corner of each panel gets a colour, and the colours
  blend across the panel. Like colouring a paper model by dabbing paint only on its corners and
  letting it run.
- **Silhouette**: the model's outline, as if it were cut out of black card.
- **Shading**: how light and shadow fall across the model.

## What the era did, in short

### 1. Budgets were small, so every triangle counted
- Crash Bandicoot (PS1, Naughty Dog) was only a few hundred triangles; a community count puts him at
  732, with **no textures at all**: his colours were vertex colours. Andy Gavin, who co-founded
  Naughty Dog, has written that Crash's gloves, back spots and pale chest were there so you could
  tell at a glance which way he was facing. Colour blocks do the work detail can't.
  ([Andy Gavin's blog](https://all-things-andy-gavin.com/tag/video-games/page/2/),
  [Retro Reversing on Crash](https://retroreversing.com/crash-bandicoot))
- On PS2, main characters were roughly **1,500 to 10,000 triangles**. Community counts put Jak
  (first game) near 9,800 and Ratchet near 6,900. Sony's own figure for Kratos in God of War II (PS2)
  is 5,700 polygons, 1,200 of them in the face; a Monster Hunter cat had 144 face polygons with its
  lighting **baked (painted) into the texture**. Background people had far fewer.
  ([PlayStation Blog: the polygonal evolution of 5 characters](https://blog.playstation.com/archive/2019/12/16/from-kratos-to-the-fearsome-rathalos-see-the-polygonal-evolution-of-5-iconic-playstation-characters),
  [Polycount forum, community counts I couldn't open to double-check](https://polycount.com/discussion/comment/2755262/))
- Naughty Dog's cinematic animator Josh Scherr has said the first Jak and Daxter used **the same
  low-poly models for gameplay and cutscenes** (Daxter didn't even have fully moving fingers). Jak II
  added high-detail cutscene models after the team saw Kingdom Hearts.
  ([GamesRadar](https://gamesradar.com/games/adventure/kingdom-hearts-forced-naughty-dog-to-go-oh-sh-t-while-making-jak-2-because-square-enixs-character-models-were-so-much-more-detailed-that-the-platformer-devs-had-to-change-course))
- **For us:** a few thousand triangles per person is right for "PS2"; a few hundred is "PS1". Our
  old people were made of many smooth spheres and tubes (round everywhere, but lumpy where pieces
  meet), which reads neither as PS2 nor as modern.

### 2. Silhouette and shape first, detail later
- Artists blocked in big shapes and checked the outline as a solid black shape before adding
  anything. If the black cut-out isn't recognisable, no amount of detail saves it.
  ([80 Level: shape language and readability](https://80.lv/articles/character-design-shape-language-and-readability/),
  [Game Developer: the basics of low-polygon models](https://www.gamedeveloper.com/design/the-basics-of-designing-and-creating-low-polygon-models))
- Give each character a "tag", one feature you'd spot from across the room: a big hairdo, a bright
  shirt, a hat.
- Spend the triangles on the **outline** (where curves show) and on the **face**; flat areas need
  almost none.
- Leave calm, plain areas next to busy ones so the eye knows where to look.

### 3. Chunky, stylised proportions
- The PS1/PS2 platformers (Crash, Spyro, Jak, Ratchet, Sly) all **exaggerate**: bigger heads, big
  hands and big feet or boots, thinner wrists and ankles. Big hands and feet read at a distance and
  survive being made of a handful of triangles; a realistic hand at that size turns into a smudge.
- Kids get a much bigger head for their body (about a third of their height to a quarter) and short
  legs; adults are about five to six heads tall instead of the real seven and a half.
- Jak-era humans tend to be long and lean, with tapering limbs, pointed shapes and big expressive
  eyes; cartoon sidekicks are round and squat. Mixing round and pointed shapes is "shape language":
  round reads friendly, square reads sturdy, pointed reads lively.
- Eyes higher on the face read older; bigger eyes read younger.

### 4. Faces painted on, not modelled
- The head was a simple shape with a nose bump, a chin and a jaw. The eyes, brows, mouth, eyelids and
  even the shading around them were **painted into the texture**. Expressions were often a **swap
  of the painted face** (open, blink, smile), exactly what our people already do.
  ([Sketchfab: an unshaded low-poly portrait](https://sketchfab.com/blogs/community/tutorial-creating-realistic-unshaded-low-poly-portrait))
- Painted faces are bold: dark upper eyelid lines, big irises with a white glint, simple strong
  brows, a short dark mouth line, a little warm shadow under the brow and nose. Fine lines vanish at
  game size.
- Small asymmetries (one brow a little higher) make a face feel alive.

### 5. Hair as solid chunks
- Hair was **a few big solid shapes** (a cap plus several chunky locks or spikes) with strands and a
  shiny band painted on. The two or three biggest chunks set the silhouette and are made first.
  ([80 Level: game hair, block the main shape first](https://80.lv/articles/techniques-for-game-character-hair-creation))
- No loose strands or see-through cards on PS1/PS2 low-poly people; the chunks hide the skull.

### 6. Clothes: folds painted, edges modelled
- Folds and creases were **painted**, often with the shadow painted in too. Only the edges that
  change the outline got geometry: cuffs, hems, collars, a belt, a rolled sleeve.
- A shirt colour, a trouser colour and a shoe colour as **three clear blocks** read far better than
  fabric weave. (Our old shirts had a fine woven texture that turns to mush at game size.)

### 7. Shading: painted light plus simple lighting
- PS1 games often had **no real-time lighting** on characters at all; shading was vertex colour or
  painted into the texture. PS2 games used simple lighting (Gouraud shading, which blends light
  smoothly across each panel) on top of textures that already had soft shadow painted in: darker
  under the chin, under the arms, between the legs, lighter on top of the head and shoulders.
  ([Blender vertex lighting write-up](https://walaber-ent.github.io/pgrc-mod/2024/11/01/vertex-lighting-in-blender.html))
- PS1 textures were tiny (often 64 or 128 pixels) and **unfiltered** (blocky pixels); PS2 textures
  were bigger (128 to 256 for a character) and smoothed. Liam's earlier art-style test didn't like
  the gritty PS1 look for the barn, so the PS2 side is the safer target.

## What this means for our three people

| Old version (A) | What the era would do |
|---|---|
| Many round spheres and tubes, smooth everywhere, lumps where they join | Fewer, bigger panels in shapes made for a body (chest, waist, calves), joins hidden by cuffs and hems |
| Realistic proportions, small hands and feet | Bigger heads, hands and shoes; thin wrists and ankles |
| Box hands with thin stick fingers | Chunky hands: a palm, a thumb and fat fingers (or a mitten) |
| Small painted eyes, fine lines | Bold painted face: big eyes, dark lids, strong brows |
| Hair as a thin cap with a few lumps | Hair as a few big solid chunks with painted strands and a shine |
| Fine woven fabric textures | Flat colour blocks, painted folds and painted shadow |

## Versions built from this (Dec 14, overnight, waiting for Liam's pick)

Same family, same clothes and colours; only the craft changes.

- **A**: the old people, unchanged (the default until Dec 23).
- **B, chunky PS2 platformer**: big heads (the kid is about three heads tall, adults about five),
  big hands and shoes, thin wrists and ankles, rounded shapes with smooth shading, hair as big
  solid locks with a painted shine band, bold painted faces, and cloth pictures with the folds and
  shadow painted in (the dad's shirt is now a soft red check).
- **C, lean polygon look**: longer legs and smaller heads, squarer and more angular shapes, flat
  panels you can see (each one shaded in a single tone), coloured with vertex colours instead of
  cloth pictures, pointed hair locks. The face stays smooth and painted. The shirt details (the
  kid's cone, the mom's V-neck, the dad's buttons and pocket) are little shapes of their own.

Both have the kid's fist round the cone, the walk (the shoes now swing with the legs, and the body
dips so the feet stay on the floor), the blink and the grin.

**D, painted (Dec 23, the default now, waiting for Liam's play-test):** the same family made in Blender
(`blender/family_people/build.py`) in the painted-pixel style: big heads and hands, hair in big chunks, light
and shadow painted into the picture, and faces drawn as pixel art (open, blink and grin, swapped like
stickers). They stand relaxed, with their weight on one leg: mom rests a hand on the kid's shoulder, dad has
one on his hip, and the kid stands on a step stool to see over the counter. Feet stay planted because the
game works out the knees from where the foot is ("inverse kinematics", explained at the top of
`person_painted.gd`). Poses are numbers at the top of that file.

**The shop (Dec 23)** is painted to match: `blender/shop_set/build.py` makes the shopfront, the street, the
room, the counter, the till and props, the cone and your tub, each as `godot/models/shop_<name>.glb`.
`godot/scripts/ending/shop_set.gd` puts them in place and adds the lettering (always sharp, never in
pixels), the glass, the sky and the lights.

**Less cartoonish (Liam, Dec 26: "a bit too cartoonish for my liking"):** look E, natural, is the one that shows: smaller,
narrower heads, small eyes, longer noses, quiet mouths. F is halfway to it, D the cartoon one. All three come from
`blender/family_people/build.py`: put `LOOK=natural` or `LOOK=between` in front of the command.

**Switching:** press **P** in the ending (E, F, D, C, B, A, E...; if someone is mid-move it waits until they
stop), or start with `-- --people=b` (or any of a to f). Pictures of every look from a few angles:
`-- --full --scene=ending --people-shots` (saves `people_shot_<look>_<view>.png`).

Where it lives: `godot/scripts/ending/person_lowpoly.gd` (the bodies and the numbers for each look,
at the top), `person_kit.gd` (the shape helpers), `person_paint.gd` (faces, cloth and hair
pictures), `person_looks.gd` (the switch and the picture sheet). Look A is still `person.gd`.
