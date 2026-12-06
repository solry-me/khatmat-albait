# Illustration brief v3: time-of-day heroes and a sticker icon set (gpt-image via Codex)

The app is now called «ختمة البيت». It has a fresher, crisper look: cream pages, near-black 2px outlines with hard offset shadows, and saturated marigold, red, cobalt, green and lilac accents.

Use the built-in image generation tool. Save each final PNG into `gpt/` next to this file with the exact filename. After each image, open it and check it against the rules; regenerate if it breaks one, up to 2 retries.

## Absolute rules (as before)
- No text anywhere: no letters, numbers, calligraphy or verses.
- A mushaf is ALWAYS CLOSED.
- No mosque domes and no logos.

## A. Time-of-day home heroes (portrait 1024×1536)
The Today screen changes with the real time of day.
- We already have day versions (`gpt/hero-day-closed.png`, `gpt/hero-day-open.png`) and night versions (`gpt/hero-night-closed.png`, `gpt/hero-night-open.png`).
- Make the three missing times **with IDENTICAL framing, wall, door, props and painting style**. Pass `gpt/hero-day-closed.png` (and the matching `-open` file for open doors) as the reference image, and change only the light, sky and colours.
- **Layout map (keep it exactly):**
  - top 36% is empty sky, kept calm for a text overlay
  - the wall and door run from 36% to 82%
  - the bottom 18% is plain flat ground
- **Look:** a bit more vivid and crisp than before. Clean, saturated light; not dusty or muddy.

1. `hero-dawn-closed.png`: just before sunrise.
   - The sky is deep blue-violet at the top, fading to soft pink and peach just above the parapet, with a few fading stars.
   - The wall is in cool, soft bluish light, and the brass lantern by the door is lit warmly.
   - The ground is plain and dark indigo (about #1A1C33).
   - The door is closed.
2. `hero-dawn-open.png`: the same dawn scene with the door open and warm lamplight pouring out.
3. `hero-golden-closed.png`: late afternoon (Asr).
   - Rich golden light with long, soft shadows.
   - The sky is warm pale gold at the top, fading to cream.
   - The ground is plain warm cream (about #FBEAD0).
   - The door is closed.
4. `hero-golden-open.png`: the same golden scene with the door open.
5. `hero-sunset-closed.png`: Maghrib.
   - The sky is a vivid gradient: orange at the parapet, through coral and magenta, to purple at the top.
   - The wall glows warm orange, and the lantern is lit.
   - The ground is plain and deep plum (about #241A2E).
   - The door is closed.
6. `hero-sunset-open.png`: the same sunset scene with the door open.

## B. Sticker icon set (square 1024×1024, TRANSPARENT background)
**One consistent style for every icon:**
- A bold, friendly **flat sticker icon**: simple chunky shapes with a **thick near-black outline (#141414) of uniform weight** around every shape.
- Flat saturated fills from the palette, with at most one small white highlight per object.
- **No gradients, no texture, no shadows, no 3D, no text.**
- The object is centred and fills about 80% of the canvas, viewed from the front or at a slight three-quarter angle.

**Palette:**
| Colour | Hex |
|---|---|
| marigold | #FFB224 |
| Sadu red | #E4572E |
| cobalt | #2F6DB5 |
| palm green | #2E9E6A |
| lilac | #9C83E0 |
| sky | #8CC7EA |
| cream | #FFF6E3 |
| wood | #8A5A3B |

Gold accents use marigold. Keep the set visually consistent, as if one designer drew them all on the same day.

1. `icon-mushaf.png`: a CLOSED mushaf, green cover with a gold diamond on the front. Standing upright.
2. `icon-house.png`: a small Najdi mud house: crenellated top, an arched red door, one lit marigold window.
3. `icon-door.png`: a painted Najdi double door, slightly open, with a marigold glow in the gap.
4. `icon-lantern.png`: a brass Ramadan lantern with a warm marigold glow inside.
5. `icon-crescent.png`: a marigold crescent moon with one small star.
6. `icon-calendar.png`: a calendar page with a green check mark.
7. `icon-calendar-gap.png`: a calendar page with one day square crossed out in red.
8. `icon-candle.png`: a short, half-melted candle with a small flame. It stands for "starting strong, then fading".
9. `icon-bell.png`: a marigold bell.
10. `icon-bell-sleep.png`: a sleeping bell, tilted, with closed eyes drawn as two small curved lines.
11. `icon-phone.png`: a smartphone with a red notification dot.
12. `icon-question.png`: a lilac speech bubble with a big question mark shape. It's a simple glyph, not a letter of any alphabet.
13. `icon-footsteps.png`: two pairs of footprints walking toward a small open door. It stands for "returning".
14. `icon-hourglass.png`: a wooden hourglass with marigold sand.
15. `icon-clipboard.png`: a clipboard with three checked lines (lines only, no writing).
16. `icon-pages.png`: a small stack of three cream pages with a marigold bookmark ribbon.
17. `icon-star.png`: a chunky eight-pointed star in marigold (Islamic geometric star).
18. `icon-gift.png`: a cobalt gift box with a marigold ribbon.
19. `icon-sun.png`: a marigold sun with short chunky rays.
20. `icon-dallah.png`: a brass dallah coffee pot.

## When done
Print the files written with their pixel sizes and whether each truly has a transparent background (check the PNG alpha channel). List anything that doesn't fully meet the brief.
