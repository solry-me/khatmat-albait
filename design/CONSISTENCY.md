# One look for each job

Hamza, 11 Dec 2026: "Consistency is a big thing we have to maintain in this project."

Consistency is kept by structure, not by eye. Each job below has **one** shared piece in `App/Design/Components.swift`. Screens build from these pieces. They don't redraw them, restyle them, or keep a private copy. If a screen needs something new, add it here and to Components first, then use it everywhere it applies.

| Job | The one piece | Rule |
|---|---|---|
| A screen's title | `ScreenHeader` | `Typo.screenTitle` (28), an optional line under it. Laid out like Home's header and Sukoon's: the title at the start, the tile at the far end. A sheet has no tile: it has the system handle at its top and closes by swiping down (Hamza, 16 Dec 2026: "for sheets we can remove the X and add a handle"), Last Ten's and the paywall's included; a flow (the pause, onboarding) has the back tile in its colour before the title, because it points back; a tab root has none. **Nothing ever stacks under a tile.** |
| A display (a month, totals, the du'a) | `.panel()` | The card face with an outline, `heroRadius`. Never raised, never pressed. |
| A group of rows | `GroupCard` + `ListRow` | A card (raised by day, flat at night), an optional title. Rows: a **neutral** icon tile, name, hint, one control. ‹ opens something in the app (`Chevron`), ↖ outside it (`OutArrow`). `DashedDivider` between rows. |
| A badge: a count, a state, a note | `Badge` | One size and one font everywhere, flat, no outline. The tone is the colour meaning: `.going` soft saffron (a count still going, «١٢ من ٢١»); `.done` palm; `.light` saffron (the odd nights, the streak, lit windows, Eid, an offer); `.plus` lilac; `.plain` plaster (a neutral note, the pause's lock). A count is always «x من y» (`Copy.Home.progress`: words, not a slash, so it can't be read backwards in a right-to-left line), never a sentence. |
| Done and chosen | No badges. **No circle ticks anywhere** (Hamza, 17 Dec 2026: "i hate the green circle tick fundamentally"). A tile **fills** when done (`DeedTile`, the reading's mushaf well: palm, dark glyph, like a Control Centre toggle). A picture **lights up** (a prayer's sky: faded until prayed). A face's **ring closes** (`FaceRing`). Only a list row carries a check, iOS's own bare checkmark at its end (`ListCheck`): palm for done (a sura read, a member's reading), deep saffron for chosen (the city, an option, a plan, what Plus includes). |
| A day | `DayTile` | A day is lit or it isn't, and only lit days draw the eye, so a month needs no legend. Done: lit saffron. Quiet (missed, or still to come): a soft well, its number faint if it's still to come. Open (a fast of Shawwal you still mark yourself): dashed. Paused: plaster. Today: a saffron ring. The record's month and the six fasts of Shawwal use the same tile. |
| A choice on a page | `OptionCard` | A frosted card; once chosen its frost turns soft saffron with a saffron ring and a bare check at the end. Onboarding, the goal editor and the paywall's plans use the same face. |
| Plus, wherever it's offered | `PlusRow` | The lilac ＋ tile and a chevron. |
| The streak | `NajdiStar` in `StreakTile` (Home's header, a button) or in a `Badge(.light, star: true)` (the record, the completion) | Always the Najdi star on saffron, and **always with its number**: a star alone means nothing. Never a flame or an SF star. The record's row in settings is the record (a calendar), not the streak. |
| A toggle that lies flat | `FlatPressStyle` | The fasts and the family's faces give a little when pressed. Raised is only for what PRESSABLE.md lists. |
| Something you mark done with its picture | `PrayerStep` (Home's prayers), `DeedTile` (Last Ten's deeds) | One tile, its name under it, nothing on its corner. A prayer's sky is faded until prayed, then lights up in full colour, always under a clear glass rim (`glassRim`, Hamza, 17 Dec 2026), which stays crisp over the faded sky; the prayer of now has its name in full ink and its pages under it (no ring). Onboarding's prayer choice uses the same faded sky and rim. A deed's tile is clear frost with an ink glyph, and fills palm with a dark glyph once done. No count beside them (the filled tiles are the count). |
| A family member today | `FaceRing` | Their face in a ring that fills with today's reading: saffron while under way, a closed palm ring once done (no tick); «أنت» under your own. Inviting is the row's last face, a dashed seat with a person-plus (never the ＋ of Plus). |

**Colour meanings.** These hold everywhere:
- **Saffron** is light and the streak: lit days, lit nights, lit windows and lanterns, the streak, the main action.
- **Palm** is done.
- **Back** is a round glass chevron (`BackTile`), like every system app's (it was a raised sky tile, after Sukoon's). Sheets close with their handle.
- **Lilac** is Plus.

**Art follows the same rule.** One scene has one source, and art carries state instead of decorating (see PRESSABLE.md):
- Home's house, the prayer minis, the pause card and the paywall all draw `SkyPainting` (the paywall's door opens as it comes up: the trial opens everything).
- The family tab draws the same house from inside: its courtyard, the cushions in a circle around the mushaf on its stand (`CourtyardScene`), in Home's hour through the same five frames.
- The Last Ten painting is a night trail through the dunes to the Eid crescent (Hamza, 15 Dec 2026: "a trail for progression"). The ten nights stand on the path as numbered markers placed by the app, lit as their deeds are done, tonight ringed; tonight's title sits in its sky. The painted path itself lights up (Hamza, 17 Dec 2026: "the trail light up with a gradient towards the last incompleted day, i didnt want a sub trail over it"): the painting ships twice, moonlit (path a little dim) and lit (path in warm lamplight), and the lit one shows along the path in full as far as the last kept night, then fades out at the night still to do (tonight, or tomorrow once all of tonight's deeds are done; after the last night, all the way to the crescent). No line is drawn over it. A missed night on the way stays a dark marker on a lit path, never red. Below the painting the page carries the dunes' blue-grey down to the night (`DuneWash`), as the other screens carry their sky. The four deeds are icons from the sticker set (gpt v19: a prayer rug, the mushaf, palms raised in du'a, a hand offering coins). The v16 deed paintings were retired: "the only screen with illustrations like that instead of icons".

**Every picture means what its words say** (Hamza, 11 Dec 2026: "It's like vibe-based designing, no mind whatsoever"):
- Every icon or illustration has one named job, and it says the same as the text beside it. If it doesn't, or if it only repeats the title, remove it. A step whose content is already the picture (the prayer minis) needs no hero.
- A colour on an icon tile must carry its meaning above (lilac for Plus). Otherwise the tile is neutral.
- A symbol never stands without its number or words. The streak star always shows its days; at zero it's an unlit star and «٠».
- One motif is not repeated across the app. Lanterns were on Last Ten, its Home card and the paywall at once; now the only one is in the courtyard, lit at Isha, because it is the only light that can exist inside the walls.
- A painting must agree with itself: one light source logic (every vent lit at Isha, or none), and the ground in the same light as the sky.

See also `GLASS.md` for how controls and content look (Liquid Glass, Dec 2026; it replaces the raised/flat rules in `PRESSABLE.md`), and `DARK.md` for the night theme.
