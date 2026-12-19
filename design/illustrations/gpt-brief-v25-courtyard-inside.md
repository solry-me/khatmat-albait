# v25: the courtyard as the inside of Home's own wall

v24 (`gpt/v24/`) fixed what the owner named on 17 Dec 2026: two doors side by side, an open door, and
vents glowing although we stand inside. A logic review then found more:

- the family sat right in front of the only gate, so anyone coming in would walk onto them;
- one central gate can't be the back of Home's wall, which has two towers with a door each;
- at Maghrib the wall was in full sun under a dark, starry sky, and the colours drifted from Home's.

So v25 starts from **Home's own paintings, mirrored**: the inside face of a wall is its mirror image.
`gpt/v25/src/house-{fajr,dhuhr,asr,maghrib,isha}-inside.png` are Home's five frames flipped left to
right (made with PIL from `gpt/v10/aligned/`). The sky, light, plaster, brushwork, scale and both
towers are Home's by construction.

## Where we stand (every frame must obey this)

- We stand **inside the house's walled courtyard**, looking at the **inside face of the front wall**
  that Home shows from the street. So it has the **same two towers, each with its one door**, at the
  mirrored positions.
- **Both doors are closed**: the family is home. We see their **inside faces**: Home's planks, studs
  and lintel, plus **one plain wooden slide bolt** across each.
- The triangle vents are **holes through the wall**: **by day each shows the sky behind it** (the
  pale sky near the horizon, clearly lighter than the plaster, with a slightly darker recessed edge
  so it reads as a hole); **at night each shows the dark night sky**. Never warm, never glowing:
  nothing behind this wall is lit.
- **The family's Qur'an circle sits on the open ground between the two doors**, so both doorways
  stay clear (nobody coming in would step on it).
- At night the only warm light is **one small lantern on the rug beside the mushaf**: the light the
  family reads by.

## The edit (Asr first)

Use the built-in image tool to **edit** `gpt/v25/src/house-asr-inside.png` and save it as
`gpt/v25/courtyard-asr.png`:

1. **Doors**: keep both doors exactly where and as big as they are, closed. Add one plain wooden
   slide bolt across the middle of each (the inside of the door). Nothing else changes on them.
2. **Vents**: every triangle vent becomes a hole showing the pale golden sky near the horizon (a
   little lighter than the plaster), with a thin darker recessed edge.
3. **A slim palm** (the same simple palm as `gpt/v24/courtyard-asr.png`) stands against the wall at
   the far left edge, in front of the plain wall section, not in front of a door.
4. **The Qur'an circle**, on the courtyard floor centred between the two doors, never extending in
   front of either doorway (it fits in the gap between them):
   - a low plain rug (muted red with one cream border band, no intricate pattern), as wide as the gap
     between the two doorways allows, sitting on the floor just in front of the wall;
   - **four** round floor cushions (muted red, ochre, dusty indigo; plain), two on each side, with room
     between them for people to sit;
   - at the centre, a plain wooden **rehal** (X-shaped stand) holding a closed **green mushaf** with a
     soft ivory page edge, large enough to read as a book on a stand at phone size (about a third of
     the rug's width);
   - one small simple metal **lantern** (domed cap, small ring, glass sides) standing on the rug just
     behind and to the right of the rehal. By day it is **unlit**: plain dark glass with a faint matt
     sheen, no reflection, no flame, no glow.
   - Nothing else: no dallah, no cups, no tray.
   - Painted at the level of detail of Home's doors and vents: simple shapes, soft edges, low
     contrast, matching Home's brushwork and texture.
5. **Change nothing else**: the sky, clouds, towers, parapets, pegs, plaster texture, wall-foot line,
   ground, camera and scale stay exactly as in the source.

## The other four hours

For each of fajr, dhuhr, maghrib and isha: **edit `gpt/v25/src/house-{hour}-inside.png`** (that
hour's own Home frame, mirrored) making **the same changes**, with the palm, rug, cushions, rehal,
mushaf and lantern **at exactly the same positions and sizes as in `gpt/v25/courtyard-asr.png`**
(open it first and match it), lit by that hour's own light. Save as `gpt/v25/courtyard-{hour}.png`.

- **Fajr** and **dhuhr**: vents show that hour's sky. Lantern unlit.
- **Maghrib**: keep the source's dusk light exactly (no added sunlight). Vents show the dusk sky.
  Lantern unlit.
- **Isha**: the source's moonlit cool light. **Vents dark**: the night sky through them, no glow (the
  source has glowing vents, because Home is seen from outside; remove that glow completely). **The
  lantern is lit**: a small warm flame glow in its glass, a soft warm pool on the rug, the cushions
  and the mushaf (the mushaf's page edge catches it), and only a faint warm touch on the wall right
  behind, falling off quickly. The doors get no light around them.

## Must not appear

- No open door, no third door, no doorway glow, no light from any wall opening.
- No people, animals, candles, fire on the ground, extra lamps, dallah, cups or other props.
- No text, letters or numbers. No sun or moon disc (the app draws them).
- No perspective into depth, no return walls, no close-ups, no light shafts, no saturated or
  patterned textiles, no colour drift from the source frame.

## Checks (regenerate a frame up to 2 times)

For each frame, before saving, answer these and regenerate if any answer is wrong:

1. Are there exactly two doors, in the two towers, both closed and bolted?
2. Is the rug entirely between the two doorways, leaving both clear?
3. Does any vent or opening glow warm? (Must be no.)
4. At night, is the lantern the only warm light, and is the mushaf lit by it?
5. Do the sky, light, colours and brushwork match the source frame (nothing more saturated)?
6. Are the props at the same positions and sizes as in `gpt/v25/courtyard-asr.png`?

Save each at 1024×1024 in `design/illustrations/gpt/v25/`. Print the sizes and, for each frame,
your answers to the six checks. Don't modify any other files.
