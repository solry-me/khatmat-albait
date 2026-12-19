# Illustration brief v5: the family house is the same house as the Today door (gpt-image via Codex)

The owner noticed the family-house painting doesn't match the Today painting:
- The roofline peaks differ: the Today wall has big triangular merlons, the house has small stepped ones.
- The windows look like they come from another app: gabled tops and flat teal shutters, nothing like the painted Najdi door.

Make them one house.

Use the built-in image generation tool, and edit the given images where it says so. Save each final PNG into `gpt/` next to this file with the exact filename, overwriting the old file. After each image, open it and check it against the rules; regenerate if it breaks one (up to 2 retries).

## Absolute rules
- No text anywhere: no letters, numbers, calligraphy or signs.
- No people, no animals, no mosque domes, no logos.

## A. The house front: the Today wall without the door (portrait 1024×1536, 5 images)
For each time of day, **edit** the matching Today painting so it shows the same wall with nothing on it:

| Input | Output |
|---|---|
| `gpt/hero-day-closed.png` | `gpt/house-day.png` |
| `gpt/hero-golden-closed.png` | `gpt/house-golden.png` |
| `gpt/hero-sunset-closed.png` | `gpt/house-sunset.png` |
| `gpt/hero-night-closed.png` | `gpt/house-night.png` |
| `gpt/hero-dawn-closed.png` | `gpt/house-dawn.png` |

- **Keep exactly as they are, pixel for pixel as far as possible:**
  - the sky
  - the big triangular merlons of the roofline (same size, shape and count)
  - the three wooden beam ends under the roofline
  - the plaster texture, colour and light
- **Remove completely, filling in with the same continuous plaster wall:**
  - the door with its frame and lintel
  - the lantern and its bracket
  - the two triangle-vent clusters
  - the plant pot
  - the bench and its cushion
  - the doorstep and the ground strip at the bottom
- The plain plaster wall must continue all the way to the **bottom edge**, with no ground, base or floor line.
- The result is a calm, empty wall under the roofline. The app places 30 small windows on it in a grid, so it must be evenly lit with no objects.

## B. The windows: small versions of the Today door (square 1024×1024, TRANSPARENT background)
Use `gpt/hero-day-closed.png` as the style reference. The window is a miniature of its door, in the same painterly style.
- **Shape:**
  - an upright **rectangle**, about 2:3, with no pointed or gabled top
  - a deep, weathered **wooden frame** like the door's frame
  - a thick wooden **lintel beam** across the top, wider than the frame, exactly like the door's lintel
- **Shutters:**
  - two painted wooden shutters
  - the same Najdi patterns as the door: rows of red, blue and mustard triangles and zigzags on cream
  - small round iron studs
- **Composition:**
  - viewed straight on, centred, filling about 80% of the canvas height
  - nothing else: no wall, no shadow on a wall, no sill objects

1. **`window-dark.png`:** the shutters **closed**. The two painted shutters meet in the middle.
2. **`window-lit.png`:** the **same window**, with identical frame, lintel, size and position (use `window-dark.png` as the reference).
   - The two shutters swing **open outward**, so you see their painted faces narrowed on the left and right, still inside the frame width.
   - The opening glows with warm golden lamplight: soft amber to pale gold, slightly brighter in the centre.

The two must line up exactly when placed on top of each other, because the app fades between them.

## When done
- Print each file with its pixel size.
- For the windows, report whether the PNG truly has a transparent background (alpha channel).
- Say anything that doesn't fully meet the brief.
