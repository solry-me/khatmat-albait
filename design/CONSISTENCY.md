# One look for each job

Hamza, 11 Dec 2026: "Consistency is a big thing we have to maintain in this project."

Consistency is kept by structure, not by eye. Each job below has **one** shared piece in `App/Design/Components.swift`. Screens build from these pieces. They don't redraw them, restyle them, or keep a private copy. If a screen needs something new, add it here and to Components first, then use it everywhere it applies.

| Job | The one piece | Rule |
|---|---|---|
| A screen's title | `ScreenHeader` | `Typo.screenTitle` (28), an optional line under it. A sheet has the sky ✕ tile; a flow (the pause) has the back tile in its colour; a tab root has none. |
| A display (a month, totals, the du'a) | `.panel()` | The card face with an outline, `heroRadius`. Never raised, never pressed. |
| A group of rows | `GroupCard` + `ListRow` | A raised card, an optional title. Rows: icon tile, name, hint, one control. ‹ opens something in the app (`Chevron`), ↖ outside it (`OutArrow`). `DashedDivider` between rows. |
| A count or progress | `CountPill` | «١٢ / ٢١» (`Copy.Home.progress`): soft saffron while it's going, palm once it's done. Flat, no outline. |
| A tick | `CheckDot` | **Palm = done** (a prayer, a deed of the night, a member's reading). **Saffron = chosen** (onboarding options, the plan's prayers, what Plus includes). Square only where several can be chosen. |
| A day | `DayTile` | Done: lit saffron. Open (missed, or still to do): dashed. Paused: plaster. Later: a faint number. Today: a saffron ring. The record's month and the six fasts of Shawwal use the same tile. |
| A choice on a page | `OptionCard` | Flat on the page; a raised soft-saffron sticker once chosen; the tick at the end. Onboarding and the goal editor use the same card. |
| Plus, wherever it's offered | `PlusRow` | The lilac ＋ tile and a chevron. |
| The streak | `NajdiStar`, `StreakTile`, `StreakIconTile` | Always the Najdi star on saffron. Home's header, the record, the settings row and the completion badge all use it. Never a flame or an SF star. |
| A toggle that lies flat | `FlatPressStyle` | The deeds of the night and the fasts give a little when pressed. Raised is only for what PRESSABLE.md lists. |

**Colour meanings.** These hold everywhere:
- **Saffron** is light and the streak: lit days, lit nights, lit windows and lanterns, the streak, the main action.
- **Palm** is done.
- **Sky** closes a sheet.
- **Lilac** is Plus.

**Art follows the same rule.** One scene has one source, and art carries state instead of decorating (see PRESSABLE.md):
- Home's house, the prayer minis and the pause card all draw `SkyPainting`.
- The Last Ten roof is Home's house, seen from its roof. Its four lanterns light with the night's four deeds.

See also `PRESSABLE.md`, which covers what is raised, what is flat and what is dashed.
