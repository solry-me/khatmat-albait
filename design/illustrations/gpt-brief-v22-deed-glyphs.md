# Brief v22: deed glyphs in SF Symbols' style

The consistency audit (17 Dec 2026) found the app's sticker icons inconsistent:
- thick black cartoon outlines;
- bright flat fills;
- mixed viewpoints;
- next to painted places and Apple's Liquid Glass.

The rule now: **paint places, and use SF Symbols for icons.** SF Symbols has nothing that means three of the Last Ten's deeds, so we draw these three as glyphs that sit beside SF Symbols as if they were part of the set. (The Quran deed uses SF's `book.closed.fill`.)

Use the built-in image generation tool. Make three separate square images, each **one solid black silhouette on a plain pure-white background**:
- no outlines drawn separately;
- no shading, gradient, texture or colour;
- no text.

Draw each in the visual weight of Apple's SF Symbols "semibold, fill": simple, geometric, smooth curves, rounded corners, and the shape filling about 80% of the square, centred. Inner details are cut out as clean white gaps, as SF Symbols do (for example a hand's fingers separated by thin white lines).

- `glyph-qiyam.png`: a **prayer rug** seen from the front, upright and straight-on: a tall rectangle with a pointed arch (mihrab shape) cut into its upper part, a short fringe at the bottom, and no pattern beyond that arch.
- `glyph-dua.png`: **two open hands raised side by side in du'a**, palms up and facing the viewer, fingers together, a small gap between the hands, as simple as SF's `hand.raised.fill` but two hands.
- `glyph-sadaqah.png`: **one open hand, palm up, seen from the side, offering two stacked round coins** resting on the palm.

Checks: regenerate an image (up to 2 times) if:
- it has any grey, colour, texture or outline effect;
- the shape is busy or not instantly readable at 24 pt;
- it doesn't look like it belongs next to SF Symbols.

Save as 1024×1024 PNGs in `design/illustrations/gpt/v22/` (create it). Print the sizes. Don't modify any other files.
