# Brief v14: Home's main door, open (five edits)

Onboarding promises «تقرأ، فيُفتح الباب»: when today's reading is done, the house's door opens. Home's painting has no open door yet, so the promise isn't kept. These five edits add it.

Use the built-in image generation tool to **edit** each input image. Open every result next to its input and check it against the rules.

## The five edits

| Input (pass it as the image to edit) | Output | Time of day |
|---|---|---|
| `gpt/v10/aligned/house-fajr.png` | `gpt/v14/house-fajr-open.png` | dawn, before sunrise |
| `gpt/v10/aligned/house-dhuhr.png` | `gpt/v14/house-dhuhr-open.png` | midday |
| `gpt/v10/aligned/house-asr.png` | `gpt/v14/house-asr-open.png` | afternoon |
| `gpt/v10/aligned/house-maghrib.png` | `gpt/v14/house-maghrib-open.png` | sunset |
| `gpt/v10/aligned/house-isha.png` | `gpt/v14/house-isha-open.png` | night |

All are square, 1024×1024.

## What changes: only the left door

The painting has two wooden doors. Change **only the left one**: the bigger door in the taller left tower, under the wooden lintel, roughly x 255–362 and y 680–888.

- The door **stands open, swung inwards**. Show the plank leaf, with its studs, turned into the doorway and seen almost edge-on against one jamb. It covers only a narrow strip of the opening.
- Through the opening is the **inside of the house**: a calm, shaded entrance with **soft warm light** coming from deeper inside. No lamp, lantern, candle or light fixture is visible. There are no people, furniture, text or decoration. Keep it simple and quiet: warm light, soft shadow, plaster.
- **Light by time of day:**
  - **Fajr:** the warm inside glows gently against the cool dawn.
  - **Dhuhr and Asr:** the inside is mostly cool shade with a soft warm glow deeper in. It is not brighter than the sunlit wall.
  - **Maghrib:** a warm glow.
  - **Isha:** warm amber light from inside. A soft, faint wedge of that light falls on the ground just in front of the doorway, about 60–80 px deep, fading out.
- The opening keeps exactly the door's current outline: the same width and height, under the same lintel.

## What must not change: everything else, pixel for pixel

The app crossfades these frames with each other and with the closed-door frames, so any shift will show. Keep **exactly** where and how they are:
- the right door (it stays **closed**);
- every building, crenellation, spout and vent;
- the lintel above the left door and the plaster around it;
- the sky, sun or moon and stars, and the ground (except the faint light wedge at Isha).

At Isha every triangle vent already glows the same soft amber. Keep them exactly as they are.

## Style

This is the same hand-painted finish as the input, with soft brush texture and canvas grain. It is not vector, not 3D and not photographic.

## Checks (regenerate up to 2 times per image)

- Put each output next to its input. Regenerate if anything outside the left doorway (plus the Isha light wedge) moved, changed colour or changed shape, especially the right door, the lintel and the vents.
- Regenerate if a lamp, lantern or any object appears inside, or if the inside is brighter than the sunlit wall at Dhuhr or Asr.
- Print every file's pixel size, and list anything that doesn't fully meet the brief. Don't modify any other files.
