# Brief v13: a simple Last Ten painting (three tries), and Home's house at night made consistent

The owner, 11 Dec 2026, on the lantern paintings: "chill with it a bit… they don't even look good with AI generation. We want something simple, aesthetic and symbolic in a way that's not overdoing it." On Home at night: "what's wrong with the home illustration at night having that 1 window segment lit and the others are not. This is the type of attention to detail I'm looking for."

Use the built-in image generation tool. Open every image after you make it and check it against its rules.

**Style for everything here:** `gpt/v10/house-isha.png`, which is Home's house at night. Match it closely:
- the calm, simple, hand-painted finish with soft brush texture and fine canvas grain;
- the deep navy sky with small faint stars;
- blue-grey moonlit plaster, stepped crenellations, triangle vents in threes and short round wooden spouts;
- **few objects and big quiet areas.**

Not vector, not 3D, not photorealistic. These paintings must look like they belong with Home's.

## Part 1: three tries at the Last Ten painting (static, one frame each)

Each is square, 1024×1024, and obeys these layout rules, because the app lays text and a button over it:
- **The top-left corner** (the left 25% of the width, the top 20% of the height) is **plain sky**.
- **The bottom 20%** is **plain, empty ground** in soft night light. The app writes the night's number there.
- **The subject sits in the middle band**, between about 25% and 78% of the height.
- Simple: **one idea, one subject**. No clutter, no props beyond what's named.
- **No lanterns, no lamps, no candles, no string lights.** No moon. No people, faces, hands or animals. No text, letters, numbers or calligraphy. No mosque, dome or minaret.

### `gpt/v13/lastten-a.png`: "Peace, until the rise of dawn" (Surat al-Qadr)
- The same Najdi houses as `house-isha.png`, seen from further away and **smaller**, a calm row of roofs and towers along the lower middle (roughly 55% to 80% of the height).
- Above them, a **vast, still, deep night sky**, much denser with small soft stars than Home's, with a very faint band of the Milky Way crossing it diagonally.
- Right on the horizon behind the roofs, the **faintest pale glow** of the dawn still to come: barely there, cool and silvery, not orange.
- The houses are dark and quiet in cool starlight. No window is lit.

### `gpt/v13/lastten-b.png`: "We sent it down on the Night of Decree" (the Quran)
- Seen straight on: the top of a Najdi roof parapet with stepped crenellations runs across the picture at about 62–78% of the height, in the same plaster as `house-isha.png`.
- Resting on the parapet, **centred**, is one carved wooden rehal (Quran stand) holding a **closed** dark-green mushaf with a simple gold border. It is about 22% of the image wide, and it is the only object.
- Behind it, the vast still night sky full of small soft stars. Soft cool starlight falls on the book.
- The bottom 20%, below the parapet, is the plain plaster face of the wall in shadow.

### `gpt/v13/lastten-c.png`: "Standing in the night" (qiyam)
- A Najdi rooftop, seen from standing height. The back parapet, with stepped crenellations, triangle vents and wooden spouts, runs across at about 40–62% of the height. The vast still starry sky is above it.
- On the plain roof floor lies **one** Sadu-pattern prayer rug (deep madder red, indigo and cream, muted in the night light), straight, its head towards the parapet, centred, at about 60–78% of the height. It is the only object, and it is empty.
- Cool starlight everywhere. Nothing else on the roof.

## Part 2: `gpt/v10/house-isha-v2.png` (an edit of Home's house at night)

**Edit `gpt/v10/aligned/house-isha.png`** (pass it as the input image). Everything must stay **exactly where it is, pixel for pixel**: the buildings, crenellations, doors, spouts, vents, the sky and its stars. The app blends this frame with the other times of day, so any shift will show. Change only these two things:

1. **The vents.** Right now exactly one triangle vent glows, the top one above the left door, and the rest are dark. That looks like a mistake. Make **every triangle vent on every building** glow with the **same** soft warm lamplight from inside: all of them, both houses, each group of three alike, gentle and even, as if every family is home tonight. It's a small warm amber glow inside each triangle, with only a faint halo on the plaster right around it. No vent is brighter than the others. Nothing else gets lit: the doors stay closed and dark.
2. **The ground.** The strip of ground along the bottom is warm tan, as if in daylight, under the moonlit walls. Make it the **cool, dim, moonlit sand of night**: muted blue-grey-beige, in the same light as the walls.

Save it as `gpt/v10/house-isha-v2.png` at 1024×1024.

**Checks:**
- Open it next to the input. Regenerate if any building, door, spout, vent or star moved or changed shape.
- Regenerate if any vent is unlit or brighter than the rest, or if anything else is lit.

## When done
Allow up to 2 retries per image. Print every file's pixel size, and list anything that doesn't fully meet the brief. Don't modify any other files.
