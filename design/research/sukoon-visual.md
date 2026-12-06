# Sukoon's visual design: notes (7 Dec 2026)

The first study (`sukoon-onboarding.md`) covered their flow and wording. This one covers how it **looks**, because ours was judged broken next to it: the vector house, the icons and the mushaf tab. Screens are in `sukoon-onboarding/01–20.png`.

We take their principles, not their brand: no copying of their art, icons, wording or colours one-for-one. Our identity stays the Najdi house and door.

## What they do

1. **One icon system, used everywhere.**
   - Every icon is a clean, filled, bold glyph from a professional set (SF Symbols-style) on a small rounded-square colour tile.
   - The tile has a dark outline and a hard bottom shadow.
   - The same tile appears in every list row, card header, benefit, paywall feature and tab.
   - Nothing is hand-drawn, so nothing looks wobbly or "off".
2. **Illustration is painted, framed, and kept apart from the UI.**
   - The one big picture (the prayer trail) is a rich painting in a rounded card with a strip of tape on the corner, a title pill and a "DAY 2 · 90" tag.
   - No illustration is drawn in code, and UI controls are never built out of illustration.
   - Progress shows by swapping the painting (day 2 vs day 90) and with a glowing marker, not by animating drawn shapes.
3. **A muted, earthy palette on warm paper.**
   - Background: warm beige (~#EFE0BF) with a faint paper grain.
   - Cards: a slightly lighter cream (~#F5EAD1).
   - Primary buttons: mustard (~#F2A922).
   - Tile colours are muted: brick, mustard, deep teal, lavender, sage, slate-teal.
   - One accent for headline emphasis: deep teal.
   - No pure saturated blues or reds.
4. **One card pattern, repeated.**
   - Cream fill, thick near-black outline (~2.5–3pt), a hard shadow under the bottom edge only, and a large radius (~22pt).
   - Row layout: icon tile → bold title + grey one-line subtitle → trailing control (arrow, check ring, toggle or counter pill).
5. **Lots of air.**
   - Each onboarding screen has one centred bold headline, a grey subtitle with a small hand-drawn mustard underline, and then the content.
   - Each card holds one idea.
   - Big empty bottom areas are left calm until the button.
6. **Small, consistent delights.**
   - Tape strips on card corners.
   - The walking figure on a dotted path as the progress bar.
   - Counter pills ("0 / 6") in mustard or sage.
   - A dashed "take your time…" button that turns solid when you're done.
7. **Tab bar.**
   - A cream pill holds three tabs (icon over label).
   - The selected tab is a mustard rounded rectangle with an outline.
   - The mushaf is a **separate** round button beside the bar, not a disc punched through it.
8. **Type.**
   - One heavy rounded sans for headlines and labels, plus a regular weight for subtitles.
   - Headlines are short and large; numbers are big (28, 61, 8) next to small labels.

## Where ours fails against this
| Ours | Problem | Rule from now on |
|---|---|---|
| Three icon systems: hand-drawn Canvas glyphs (tab bar, sliders), gpt-image sticker icons, and SF Symbols, plus SF's text-size glyph, which draws «عع» in Arabic and reads like "٤٤". | Inconsistent; the hand-drawn ones look broken. | **One set: SF Symbols, filled, bold, in colour tiles.** No hand-drawn glyphs. Gpt stickers only as big spot art, if at all. |
| The house, clouds, sun, parapet and windows drawn in SwiftUI shapes. | Reads as clip-art; it's the worst screen. | **Art comes from the painter, in a card. UI is UI.** Never draw illustrations in code. |
| v3 palette: cobalt #2F6DB5, red #E4572E, bright marigold. | Toy-like and loud. | Muted earthy tones on warm paper with grain. |
| Mushaf disc overlapping the tray, with the tray outline crossing it. | Looks broken. | A separate round mushaf button beside a pill bar. |
| Today and house headers stack greeting + date + streak chip + settings, and name + dedication + badge + code tag. | Busy. | Fewer elements: one title, one subtitle, one action. |
| Mixed outline weights (1.5 / 2 / 2.5). | Uneven. | One outline weight and one shadow depth everywhere. |

## What still works (keep)
- The painted time-of-day door on Today. The art is the strongest thing we have; it just needs a calmer frame around it.
- Card-and-step-button tactility, Alexandria for headlines, and the Arabic-first copy.
