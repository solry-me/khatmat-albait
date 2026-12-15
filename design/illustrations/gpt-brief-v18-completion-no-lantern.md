# Brief v18: the completion painting without its lantern

The «تمّت قراءة اليوم» screen shows `design/illustrations/gpt/door-open.png`: the open Najdi door onto a majlis with
a mushaf on a wooden rehal. A brass lantern stands on the carpet just right of the rehal, and the app's rules ban
lanterns (they were overused). A design review caught it on 15 Dec 2026.

Use the built-in image tool to **edit** `design/illustrations/gpt/door-open.png` (open it first).

## The edit

- Remove the **brass floor lantern** standing on the carpet to the right of the wooden Quran stand, inside the room.
- Fill its place with what would be behind it: the patterned red carpet on the floor and the floor cushion and
  bolster behind, continuing their patterns and the warm interior light naturally.
- Also remove the **wall lantern** on its iron bracket on the outside wall at the right of the door; fill with the
  same plain sand-coloured plaster wall and keep the small triangular vents below it.
- Change nothing else: same composition, framing, palm, doors, niches with the dallah and basket, mushaf and
  rehal, cushions, colours, light and brush texture. Same size, 1254×1254.

## Must not appear

- No lanterns, lamps, candles or fire anywhere.
- No text, letters or numbers.

## Output

Save the result as `design/illustrations/gpt/v18/door-open-edit.png` (create the folder). Look at it: if a lantern
is still visible, or the carpet where it stood looks smeared or broken, edit again (up to 2 more times).

## What was used

gpt-image redrew the whole picture (its cushions and textures drift), and the completion screen crossfades the
closed door into the open one, so only two regions were taken from the edit, after lining it up with
`scripts/align_pair.py`: the room inside the doorway (no floor lantern) and the wall right of the door (no wall
lantern, in both `door-open.png` and `door-closed.png`). Everything else is the original painting.
