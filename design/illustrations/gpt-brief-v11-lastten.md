# Brief v11: the last ten nights, on the roof of Home's house (gpt-image via Codex)

The Last Ten page opens on a painting. In the app it is **alive**: the roof has four lanterns, one per deed of the night (night prayer, Quran, du'a, charity), and each lantern lights when its deed is done. The app does this by showing a dark frame and revealing a lit frame around each lantern. So this brief makes **two frames of exactly the same picture**: one with all four lanterns lit, one with all of them dark.

Use the built-in image generation tool.
- **Main style reference:** `gpt/v10/house-isha.png`, which is Home's house at night. Match its buildings, plaster, crenellations, triangle vents, wooden spouts, deep navy sky, small faint stars and calm hand-painted finish. This is the **same house, seen from its own roof**.
- **Lantern reference:** `gpt/cut-lantern-hanging.png`. The four lanterns are this same lantern design.
- **Outputs:** `gpt/v11/lastten-lit.png` and `gpt/v11/lastten-dark.png`, square 1024×1024.

## 1. `gpt/v11/lastten-lit.png` (generate first)

A Najdi rooftop terrace at night, seen from inside the terrace, straight on, at standing eye level.

**Composition, top to bottom (as a share of the image height):**
- **0–16%:** calm deep navy night sky with small faint stars. No moon, no bright spot, no clouds.
- **At about 16%:** one straight, dark wooden beam (rough palm-trunk / athl wood, like the house's spouts) runs horizontally across the whole width, from edge to edge.
- **Four lanterns** hang from the beam on short brass chains, at about **20%, 40%, 60% and 80% of the width**. The first and third hang a little lower (body from about 22% to 40% of the height), the second and fourth a little higher (about 20% to 36%). Each lantern is about 9% of the image width. They are the same design as the reference lantern. Keep clear sky or wall between them, so each one's glow reads on its own.
- **36–64%:** the terrace's back parapet wall runs the full width. It is the same mud-plaster wall as Home's houses, with stepped triangular crenellations along its top edge at about 40%, a few triangle vents in threes, and one or two short wooden spouts. Just above the parapet, the tops of a few neighbouring Najdi houses and towers rise against the sky, dark and far away. One small distant window may glow faintly.
- **64–100%:** the terrace floor, plain smooth packed earth.
  - A Sadu-pattern prayer rug (deep madder red, indigo and cream) lies on the floor a little left of centre, at about 64–80%, angled slightly.
  - On the right, a small carved wooden rehal (Quran stand) holds a **closed** green mushaf. The book is closed. No pages, no writing.
  - On the left, a small brass dallah (coffee pot) and a little bowl of dates on a tray.
  - **The bottom 18% (82–100%) is empty floor.** The app writes the night's number over it, so nothing may stand there.

**Light (lit frame):** all four lanterns are lit. Each has a warm candle flame and saffron-gold glowing glass (#F5B21E to #FFC845). Each throws a soft, warm, round pool of light onto the parapet wall behind and below it, and a little onto the floor. Away from the lanterns, the scene is in cool blue-grey starlight, exactly like the plaster in `house-isha.png`. The contrast between warm pools and the cool night is the point.

**Finish:** the same warm hand-painted gouache-and-oil storybook finish as `house-isha.png`, with soft brush texture and fine canvas grain. Simple, calm shapes. Not vector, not 3D, not photorealistic.

## 2. `gpt/v11/lastten-dark.png` (an edit of the lit frame)

Make this by **editing `gpt/v11/lastten-lit.png`** (pass it as the input image). Keep everything exactly where it is, pixel for pixel: the beam, the four lanterns and their chains, the parapet, crenellations, vents, spouts, neighbouring houses, rug, rehal, book, dallah, dates and floor. **Change only the light:**
- All four lanterns are **unlit**: no flame, no glow. The glass is dark smoky amber-brown and the brass catches only faint cool starlight on its edges.
- No warm pools of light anywhere. The whole terrace is in the same cool blue-grey starlight as `house-isha.png`.
- The sky and stars stay exactly as they are.

## Rules (both frames)
- No people, no faces, no hands, no animals.
- No text, letters, numbers, Arabic script or calligraphy anywhere, including on the lanterns, rug or book.
- The mushaf is closed. Never an open book.
- No moon, no mosque, dome or minaret, no Christmas imagery, no string lights.

## Checks
Open each image after generating it.
- **Lit frame:** regenerate if any of these is off: the beam isn't at about 16%; there aren't exactly four lanterns at about 20/40/60/80% of the width; something stands in the bottom 18%; there's a moon; there's text; the book is open; the style doesn't match `house-isha.png`.
- **Dark frame:** open it next to the lit frame. Regenerate if anything moved, changed shape, appeared or disappeared, or if any lantern still glows.

Allow up to 2 retries for each. When done, print both files' pixel sizes and say anything that doesn't fully meet the brief.
