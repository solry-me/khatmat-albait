# Brief v21: the family painting, made from Home's own painting

The owner (17 Dec 2026) on v20's majlis: "Illustration is too detailed relative to the others. Make sure everything is consistent. Also it has a different geometry and perspective [from] the one in home... You have to really be critical."

He's right. Side by side with Home's house (`design/illustrations/gpt/v10/aligned/house-asr.png`):

| | Home's house | v20 majlis |
|---|---|---|
| Camera | Straight-on elevation; the ground is a thin strip; the horizon sits low | Three-quarter view into a room; receding lines |
| Scale | Small architecture in a big calm sky | Close-up; props fill the frame |
| Detail | Simple shapes, plaster texture, no patterns | Dense sadu patterns everywhere |
| Colour | Soft, low contrast, one gentle light | Saturated reds and indigo; dramatic light shafts |

So the family picture must be drawn **in Home's language**. Don't generate a new scene: **edit Home's painting itself**, so the canvas, brush texture, sky, light, horizon height and scale stay identical by construction.

## The edit

Use the built-in image tool to **edit** `design/illustrations/gpt/v10/aligned/house-asr.png` (open it first, and look at it closely).

**Keep exactly as they are:**
- the whole sky (its colour, clouds and light);
- the camera: straight-on, the same eye level;
- the horizon, and the height at which the wall stands on the ground;
- the paint, brush texture, canvas grain and soft low-contrast palette;
- the light from the right.

**Change only the building into the inside of the same house's courtyard (الحوش):**
- The wall becomes **the courtyard's inner wall**, seen straight-on. It is one continuous wall at the same height and scale as the house front, with the same crenellated parapet line, plaster, wooden pegs and small triangular vents. It has **no towers** and **one plain wooden door**, a little left of centre, the same size and style as the house's doors.
- **On the ground strip in front of the wall**, a small gathering seen straight-on at the same eye level:
  - a low **plain rug** (one muted red with a simple cream border band, **no intricate pattern**);
  - **six round floor cushions** (muted red, ochre and dusty indigo, plain or with one simple stripe), set in a flattened oval around the middle;
  - a small plain **wooden rehal** holding a closed **green mushaf** at the centre.
- These props are **small and simple**, painted at exactly the same level of detail as the house's doors and vents: simple shapes, no fine patterns, no hard highlights. They sit on the ground strip and don't rise above the bottom third of the wall.
- The ground strip may be a little deeper than in the house painting, only if the cushions need room. The wall's foot moves up by **at most 6% of the height**.

## Variants

- `courtyard-asr-a.png`: the edit as described.
- `courtyard-asr-b.png`: the same, with **one young palm** standing against the wall at the far left (simple, the same soft finish), for a little life.

## Must not appear

- No people, animals, lanterns, lamps, candles or fire.
- No text, letters or numbers.
- No sun or moon disc (the app draws them).
- No perspective lines into depth; no close-ups; no dramatic light shafts; no saturated or patterned textiles.

## Checks (regenerate up to 2 times)

Compare each result **side by side with `house-asr.png`**. Regenerate it if:
- the sky, light, horizon, wall height or scale differs;
- the props are more detailed, sharper or more saturated than the house's doors;
- anything sits in depth or perspective instead of straight-on;
- the six cushions don't read as gathered around the mushaf.

Save as 1024×1024 PNGs in `design/illustrations/gpt/v21/` (create it). Print the sizes and list anything that doesn't fully meet the brief. Don't modify any other files.

## Chosen: variant B. Follow-up: the other four prayer times

Use the built-in image tool to **edit** `design/illustrations/gpt/v21/courtyard-asr-b.png` four times, changing **only the sky, the light and the shadows**, so each matches Home's frame of the same name in `design/illustrations/gpt/v10/aligned/` as closely as possible (open each house frame first and copy its sky, light and plaster tone):

- `courtyard-fajr.png` ← `house-fajr.png`
- `courtyard-dhuhr.png` ← `house-dhuhr.png`
- `courtyard-maghrib.png` ← `house-maghrib.png`
- `courtyard-isha.png` ← `house-isha.png` (moonlit, cool; the cushions and mushaf still visible; no lamps or glowing vents)

Everything else stays exactly where it is (wall, parapet, pegs, vents, door, palm, rug, cushions, rehal, mushaf). No sun or moon disc, no people, no text. Save each at 1024×1024 in `design/illustrations/gpt/v21/`. Regenerate a frame (up to 2 times) if anything moved, appeared or disappeared, or if its sky and light don't match the house frame. Print the sizes. Don't modify any other files.
