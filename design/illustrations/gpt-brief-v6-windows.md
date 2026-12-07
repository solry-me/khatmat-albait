# Illustration brief v6: real Najdi windows for the tower house (gpt-image via Codex)

The family house in «ختمة البيت» is a tall Najdi mud house: 5 floors of 6 windows, one window per juz of the Qur'an, with the house's front door at the bottom. The last windows were miniature doors (door knockers, door patterns), which made no sense on a wall. Make **real windows**.

Use the built-in image generation tool. Save each final PNG into `gpt/` next to this file with the exact filename, overwriting the old file. After each image, open it and check it against the rules; regenerate if it breaks one (up to 2 retries).

## Rules
- No text, letters or numbers. No people.
- **Not a door:**
  - no door knockers or ring pulls
  - no studs in rows
  - not the door's zigzag panels
  - no handles reaching the bottom
- Transparent background, with nothing around the window: no wall, no shadow on a wall.
- The same painterly style and warm wood as `gpt/hero-day-closed.png` (pass it as the style reference).

## The window (square canvas 1024×1024)
A small traditional **Najdi mud-house window**, seen straight on and centred, filling about 75% of the canvas height.
- **Shape:**
  - a nearly square opening, slightly taller than wide (about 5:6)
  - a deep, weathered, dark wooden frame
  - a short, thick wooden lintel beam on top, sticking out a little on each side
  - a simple wooden sill below
- **Shutters:**
  - two small wooden shutters of weathered natural wood (warm brown planks)
  - each has a thin painted band along its top edge: one row of tiny red, blue and mustard triangles, as a gentle nod to the door
  - one small iron latch in the middle

1. **`window-dark.png`:** shutters **closed**, meeting in the middle.
2. **`window-lit.png`:** the **same window**, with identical frame, lintel, sill, size and position. Use `window-dark.png` as the reference.
   - The shutters stand **open**, swung outward, and seen narrowed at the left and right edges, still inside the frame width.
   - The opening glows with warm lamplight: amber to pale gold, brightest in the middle.

The two must line up exactly when placed on top of each other, because the app fades between them.

## When done
- Print each file with its pixel size, and whether it truly has a transparent background (alpha channel).
- Say anything that doesn't fully meet the brief.
