# v24: the courtyard has to make sense as a place

The owner, 17 Dec 2026, on v23 (`gpt/v23/courtyard-*-e.png`):

> why is there a door beside another door. Second of all the door is open, that's stupid. Third the
> perspective is supposed to be from the inside of the house, so how can light come from windows.

He is right on all three. v23 was checked against Home's style (horizon, scale, palette, level of
detail) but never against the question "could this place exist, seen from where we stand?"

## Where we stand (the logic every frame must obey)

- We are **inside the house's walled courtyard**, looking at the **inner face of the front wall**:
  the same wall Home's painting shows from the street, seen from behind.
- The house has **one way in**: the entrance door in the raised middle block (the gate tower). It is
  **closed**: the family is home, inside, together. We see the **inside face** of Home's timber door:
  the same planks and studs, plus one plain wooden slide bolt across it.
- There is **no second door** in this wall.
- The triangle vents are **holes through the wall**. From inside, **by day each hole shows the sky
  behind it** (small triangles of that frame's sky colour, a little brighter than the plaster). **At
  night they show the dark night sky**: never warm, never glowing. Nothing behind this wall is lit.
- At night the only warm light is **inside the courtyard with the family**: one simple lantern
  standing at the corner of the rug (see below). It lights the rug, the cushions, the mushaf and a
  soft warm wash on the wall and door just behind them, falling off quickly. Everything else is
  cool moonlight.

## The edit

Use the built-in image tool to **edit** `design/illustrations/gpt/v23/courtyard-asr-e.png` and save
the result as `design/illustrations/gpt/v24/courtyard-asr.png`:

1. **Remove the plain door left of the tower.** Continue the plain plaster wall there with the
   same row of wooden pegs and add one triangle-vent cluster at the same height as the vent cluster
   on the far right, so the wall is symmetric about the tower.
2. **Close the tower's door.** The open double door becomes a closed one: the two leaves shut flat
   in the doorway, the same timber, studs and lintel as Home's doors (open
   `design/illustrations/gpt/v10/aligned/house-asr.png` and match them), with one plain wooden slide
   bolt across the middle. Nothing visible inside, and no light from the doorway or on the floor in
   front of it.
3. **Vents as holes**: every triangle vent (the tower's and both wall clusters) shows the orange Asr
   sky through it.
4. **Add one lantern** standing on the floor at the right-hand front corner of the rug, beside the
   dallah: a simple traditional metal lantern with a domed cap and a small ring on top, glass sides,
   about as tall as the dallah is wide times two, painted as simply as Home's doors. By day (this
   frame) it is **unlit**: its glass shows a faint reflection of the sky, no flame and no glow.
5. **Change nothing else**: the sky, the wall's height and parapet, the tower's height and parapet,
   the pegs, the palm, the rug, the six cushions, the rehal with the green mushaf, the dallah and
   cups, the camera, the scale, the brushwork and the finish all stay exactly as they are.

Then edit `gpt/v24/courtyard-asr.png` four times, changing **only the sky, the light and the
shadows**, so each matches the v23 frame of the same hour (open each first and copy its sky and light):

- `gpt/v24/courtyard-fajr.png` ← `gpt/v23/courtyard-fajr-e.png` (lantern unlit; vents show the lilac
  dawn sky)
- `gpt/v24/courtyard-dhuhr.png` ← `gpt/v23/courtyard-dhuhr-e.png` (lantern unlit; vents show the pale
  blue sky)
- `gpt/v24/courtyard-maghrib.png` ← `gpt/v23/courtyard-maghrib-e.png` (lantern unlit; vents show the
  dusk sky)
- `gpt/v24/courtyard-isha.png` ← `gpt/v23/courtyard-isha-e.png`: moonlit and cool. **The lantern is
  lit**: a small warm flame glow inside its glass and a soft warm pool on the rug, cushions and
  mushaf, a faint warm wash up the closed door behind, fading quickly. **The vents are dark** (the
  night sky through them, no glow). The door stays closed with no light around it.

## Must not appear

- No second door, no open door, no doorway glow.
- No glowing vents, windows or wall openings in any frame.
- No people, animals, candles, fire on the ground, extra lamps or extra props.
- No text, letters or numbers. No sun or moon disc (the app draws them).
- No perspective into depth, no close-ups, no light shafts, no saturated or patterned textiles.

## Checks (regenerate a frame up to 2 times)

For each frame, before saving, answer these and regenerate if any answer is wrong:

1. How many doors are in the wall? (Must be exactly one, in the tower.)
2. Is that door closed, with nothing visible through it? (Must be yes.)
3. Does any vent or opening glow warm? (Must be no. By day the vents show sky; at night, dark sky.)
4. Where does the warm light come from at night? (Only the lantern at the rug's corner.)
5. Did anything other than the listed changes move, appear or disappear? (Compare with
   `gpt/v23/courtyard-asr-e.png` side by side.)
6. Does the sky and light match the v23 frame of the same hour?

Save each at 1024×1024 in `design/illustrations/gpt/v24/` (create it). Print the sizes, and for
each frame print your answers to the six checks. Don't modify any other files.
