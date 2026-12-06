# Illustration brief v4: the family house front, in five lights (gpt-image via Codex)

The family screen of «ختمة البيت» shows the family's house. The app places 30 small painted windows (one per juz of the Qur'an) on the wall in a grid, and writes the family's name in the sky. You paint the house front **without any windows or doors**: a calm wall for the app to place them on.

Use the built-in image generation tool. Save each final PNG into `gpt/` next to this file with the exact filename. After each image, open it and check it against the rules; regenerate if it breaks one (up to 2 retries).

## Absolute rules
- No text anywhere: no letters, numbers, calligraphy or signs.
- No windows, no doors, no people, no animals, no mosque domes, no logos.
- The large wall area must be EMPTY and evenly lit. The app draws on it.

## Style
- Match `gpt/hero-day-closed.png` exactly: the same painterly mud-plaster texture, the same stepped Najdi crenellations on the parapet, and the same wooden beam ends under the roofline. Pass it as the reference image.
- A bit vivid and crisp, not dusty.

## Layout map (portrait 1024×1536, keep exactly)
- **0–30% height: open sky**, calm and empty, for a text overlay.
  - The tips of a few date-palm fronds may enter from the far LEFT edge only, using at most 18% of the width, in the upper part of the sky.
  - Nothing on the right half of the sky.
- **30–36%:** the crenellated parapet running edge to edge across the whole width. Just under it, a row of 4–6 small triangular vent holes in clusters of three (as in the reference) and the wooden beam ends.
- **36–100%:** a broad, flat, front-on plaster wall filling the rest of the picture to the bottom edge. No ground, no base and no objects; just gentle plaster texture and soft light that is even across the wall.

## The five images
1. **`house-day.png`:** late morning.
   - Clear soft-blue sky.
   - Warm sand-coloured plaster in gentle sunlight.
2. **`house-golden.png`:** late afternoon (Asr).
   - Rich golden light.
   - Sky pale gold fading to cream.
   - Warm honey-coloured plaster.
3. **`house-sunset.png`:** Maghrib.
   - Vivid sky: purple at the top, through magenta and coral, to orange at the parapet.
   - The wall glows warm orange.
4. **`house-night.png`:** night.
   - Deep navy sky with a few small stars and a thin crescent moon in the upper LEFT area (not on the right half).
   - The wall is in soft, dim moonlight: muted brown and blue-grey, clearly darker than by day, so small lit windows will glow against it.
5. **`house-dawn.png`:** just before sunrise.
   - Sky deep blue-violet at the top, fading to pink and peach at the parapet, with a few fading stars.
   - The wall in cool, soft bluish light.

Generate `house-day.png` first. Then use it as the reference for the other four, so the framing, parapet, vents, palm and wall are **identical** and only the light, sky and colours change.

## When done
Print each file with its pixel size, and say anything that doesn't fully meet the brief.
