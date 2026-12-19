# Brief v19: the night deeds as sticker icons

The owner (16 Dec 2026), on the Last Ten page: the four deed paintings "look off", because it's "the only screen with illustrations like that instead of icons". The deeds now use the app's own **sticker icon set**, the same set as the onboarding icons. Reading the Qur'an reuses `icon-mushaf.png`. Three new icons are needed.

Use the built-in image generation tool to **generate** them. Look at each result and check it against the rules.

## Reference for style (open these first)

Match these exactly: same outline weight, same flat fills, same chunky friendly shapes. They must look like they were drawn by the same designer on the same day.

- `design/illustrations/gpt/icon-mushaf.png`
- `design/illustrations/gpt/icon-dallah.png`
- `design/illustrations/gpt/icon-gift.png`
- `design/illustrations/gpt/icon-crescent.png`

## Style (the same as the set)

- A bold, friendly **flat sticker icon**: simple chunky shapes with a **thick near-black outline (#141414) of uniform weight** around every shape.
- Flat saturated fills from the palette, with at most one small white highlight per object.
- **No gradients, no texture, no shadows, no 3D, no text.**
- The object is centred and fills about 80% of the canvas, viewed from the front or at a slight three-quarter angle.
- **Transparent background**, square 1024×1024 PNG.

Palette: marigold #FFB224, Sadu red #E4572E, cobalt #2F6DB5, palm green #2E9E6A, lilac #9C83E0, sky #8CC7EA, cream #FFF6E3, wood #8A5A3B. Skin: a warm tan #D9A273 with a slightly darker #B9805A for the palm creases.

## The icons

1. `icon-deed-qiyam.png` (قيام الليل, the night prayer): a **prayer rug** (سجادة), seen from slightly above at a three-quarter angle, so it reads as a rug lying flat. Sadu red field, a simple cream **mihrab arch** shape woven at the top end, a cream border band, and short marigold fringe at both short ends. Nothing on it, no person.
2. `icon-deed-dua.png` (الدعاء, supplication): **two hands raised side by side, palms up and open towards the viewer, cupped slightly**, in the gesture of du'a, with a small gap between them, and the white cuffs of a thobe at the wrists. Only the hands and a little of the forearms. The fingers are relaxed and slightly apart, five on each hand. The hands must not touch each other and must not look like clapping or praying-hands pressed together.
3. `icon-deed-sadaqah.png` (الصدقة, charity): **one open hand, palm up, held out and offering three marigold coins** stacked loosely in the palm, with a white thobe cuff at the wrist. Five fingers. The coins are plain discs with a thick outline and no symbols on them.

Make two versions of the du'a and charity icons (`-a` and `-b` before `.png`) and one of the rug.

## Must not appear

- No text, letters, numbers or symbols on anything (none on the coins).
- No faces, no full people.
- No lanterns, candles, mosques, domes or minarets.
- No background colour, no frame, no ground shadow.

## Format and checks

- Save in `design/illustrations/gpt/v19/`.
- Regenerate a result (up to 2 times) if it can't be recognised at 50×50 pixels, if any hand has the wrong number of fingers or looks distorted, if the hands look like clapping, if the background isn't transparent, or if the outline weight or fills don't match the reference set.
