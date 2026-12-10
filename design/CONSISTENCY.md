# One look for each job

Hamza, 11 Dec 2026: "Consistency is a big thing we have to maintain in this project."

Consistency is kept by structure, not by eye. Each job below has **one** shared piece in `App/Design/Components.swift`. Screens build from these pieces. They don't redraw them, restyle them, or keep a private copy. If a screen needs something new, add it here and to Components first, then use it everywhere it applies.

| Job | The one piece | Rule |
|---|---|---|
| A screen's title | `ScreenHeader` | `Typo.screenTitle` (28), an optional line under it. Laid out like Home's header and Sukoon's: the title at the start, the tile at the far end. A sheet has the sky ✕ (`CloseTile`) at the far end, Last Ten's included; a flow (the pause) has the back tile in its colour before the title, because it points back; a tab root has none. **Nothing ever stacks under a tile.** |
| A display (a month, totals, the du'a) | `.panel()` | The card face with an outline, `heroRadius`. Never raised, never pressed. |
| A group of rows | `GroupCard` + `ListRow` | A raised card, an optional title. Rows: icon tile, name, hint, one control. ‹ opens something in the app (`Chevron`), ↖ outside it (`OutArrow`). `DashedDivider` between rows. |
| A badge: a count, a state, a note | `Badge` | One size and one font everywhere, flat, no outline. The tone is the colour meaning: `.going` soft saffron (a count still going, «١٢ / ٢١»); `.done` palm; `.light` saffron (the odd nights, the streak, lit windows, Eid, an offer); `.plus` lilac; `.plain` plaster (a neutral note, the pause's lock). A count is always «x / y» (`Copy.Home.progress`), never a sentence. |
| A tick | `CheckDot` | **Palm = done** (a prayer, a deed of the night, a member's reading). **Saffron = chosen** (onboarding options, the plan's prayers, what Plus includes). Square only where several can be chosen. |
| A day | `DayTile` | A day is lit or it isn't, and only lit days draw the eye, so a month needs no legend. Done: lit saffron. Quiet (missed, or still to come): a soft well, its number faint if it's still to come. Open (a fast of Shawwal you still mark yourself): dashed. Paused: plaster. Today: a saffron ring. The record's month and the six fasts of Shawwal use the same tile. |
| A choice on a page | `OptionCard` | Flat on the page; a raised soft-saffron sticker once chosen; the tick at the end. Onboarding and the goal editor use the same card. |
| Plus, wherever it's offered | `PlusRow` | The lilac ＋ tile and a chevron. |
| The streak | `NajdiStar` in `StreakTile` (Home's header, a button) or in a `Badge(.light, star: true)` (the record, the completion) | Always the Najdi star on saffron, and **always with its number**: a star alone means nothing. Never a flame or an SF star. The record's row in settings is the record (a calendar), not the streak. |
| A toggle that lies flat | `FlatPressStyle` | The deeds of the night and the fasts give a little when pressed. Raised is only for what PRESSABLE.md lists. |

**Colour meanings.** These hold everywhere:
- **Saffron** is light and the streak: lit days, lit nights, lit windows and lanterns, the streak, the main action.
- **Palm** is done.
- **Sky** closes a sheet.
- **Lilac** is Plus.

**Art follows the same rule.** One scene has one source, and art carries state instead of decorating (see PRESSABLE.md):
- Home's house, the prayer minis and the pause card all draw `SkyPainting`.
- The Last Ten painting is the family's roof made ready. Each of its four lanterns lights the thing its deed is done with: the rug, the mushaf, the sky, the dates set aside to give.

See also `PRESSABLE.md`, which covers what is raised, what is flat and what is dashed.
