# Brief v10b: the big house painting at the other four times of day, plus the sun and moon

`gpt/v10/house-dhuhr.png` is the approved midday frame of the big house painting for Home. The app blends between frames as the real time passes, so every frame must have **exactly the same buildings in exactly the same place, pixel for pixel**. Only the light, the sky and the colours change. If a building, a door, a vent or a spout moves even slightly, the blend will look doubled.

Use the built-in image generation tool. Make each frame by **editing `gpt/v10/house-dhuhr.png`** (pass it as the input image), with that time's prayer mini as the colour and light reference. Save each at 1024×1024.

| Output | Mini to match (colour and light reference) |
|---|---|
| `gpt/v10/house-fajr.png` | `gpt/sky-fajr.png` |
| `gpt/v10/house-asr.png` | `gpt/sky-asr.png` |
| `gpt/v10/house-maghrib.png` | `gpt/sky-maghrib.png` |
| `gpt/v10/house-isha.png` | `gpt/sky-isha.png` |

## Each frame
- **Fajr (first light):** the mini's indigo-violet sky at the top, fading into a soft pink glow just above the roofs. The walls are cool and lavender-grey, lit softly from the sky, with no direct sun. No stars.
- **Asr (late afternoon):** the mini's warm apricot-gold sky. The walls glow warm gold in low sun from the left, with longer soft shadows falling to the right under the crenellations and spouts.
- **Maghrib (sunset):** the mini's deep plum and violet sky, warming to an orange glow along the roofline, strongest on the left where the sun has just set. The walls are warm and dim, catching orange light, with a few faint stars high up.
- **Isha (night):** the mini's deep navy sky with small faint stars. The walls are dark blue-grey moonlit plaster. **One small window glows warm** on the left tower, above its door, as in the mini. That is the only light. The doors stay closed and dark.

## In every frame
- Same buildings, same positions, same sizes, same doors, vents and spouts as the input.
- The same plain sandy ground strip along the bottom, in that hour's light.
- **No sun, moon or bright disc in the sky.** The app adds those separately. Keep the sky calm.
- The same warm hand-painted gouache-and-oil finish, with soft brush texture and fine canvas grain.
- No text, letters, numbers or calligraphy.
- No people or animals.
- No mosque, dome or minaret.
- No new objects.

## Then: the sun and the moon on black
Generate one more image, `gpt/v10/sprites.png`, 1024×1024 on a **pure black (#000000) background**. It is not an edit.
- **Left half:** the sun. A soft, warm, pale-gold painted disc about 120 px across, with a gentle glow fading to black about 3 times its size. Centred at about (256, 512).
- **Right half:** a thin crescent moon, warm ivory, about 150 px tall, with a faint soft glow. Centred at about (768, 512).
- Everything else is pure black: no stars, no texture, no vignette.
- The same painterly finish as the paintings, not a hard vector shape.

## Checks
After each frame, open it next to `house-dhuhr.png` and its mini.
- Regenerate if the buildings shifted, changed shape or gained or lost details.
- Regenerate if there's a sun or moon disc.
- Regenerate if the colours don't match the mini.

Allow up to 2 retries per frame. When done, print every file's pixel size and say anything that doesn't fully meet the brief.
