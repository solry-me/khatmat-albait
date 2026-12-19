# What you can press, and what you can't

> **Superseded for looks by `GLASS.md` (16 Dec 2026).** The raised "step", the ink outlines and the sky back tile below were the sticker language taken from Sukoon; they're gone. What you can press now floats on Liquid Glass, and what you can't is content (card faces, no outline). The principle on this page still holds: a thing that presses must look different from a thing that doesn't. The table is kept for history.

Which shared piece does each job (headers, panels, counts, ticks, days, options) is in `CONSISTENCY.md`.

Sukoon's cards and labels look alike, so you can't always tell what's clickable (owner, 8 Dec 2026). Then the same raised look got overused here: "these should just be flat buttons". So:

**The raised look (an ink edge underneath) is for the few things that act:**
- the main button on a screen;
- the back tile;
- the prayer tiles and the deed tiles of the last ten nights (the same tile);
- the header tiles (Home's streak and settings: solid colour, after Sukoon's settings button).

**Everything else that you press is flat. Everything you can't press is flat too, but has no outline, or a dashed one.**

| What it is | How it looks | Examples |
|---|---|---|
| **Main action** | Raised: a coloured face, a 2 pt ink outline and a hard ink edge underneath. It presses down. | «بدء الوقفة», «متابعة القراءة», the pray button on Home |
| **Back** | One raised **sky** tile (after Sukoon's), the same everywhere (`BackTile`): a chevron before the title in a flow. **Sheets have no ✕**: the system handle at the top, and a swipe down closes them (`paperSheet`) | The pause screens and onboarding; the handle on Settings, the record, the goal, Last Ten, the paywall, the family sheets |
| **Secondary action** | **Flat**: a paper face and an ink outline. It darkens when pressed. | «أنهيتُ صلاتي», «تعديل الاختيار»; small and ending in ‹, the way into the last ten nights at the top of Home's day card |
| **A choice among a few** | **Flat** outlined capsules; the chosen one is filled saffron | Pause length, which prayers to read after |
| **A row that opens something** | Flat row ending in ‹ (inside the app) or ↖ (outside) | The reading line, settings rows |
| **A container** | A paper card with an outline, and by day a raised edge. **At night it has no step**: a step in the dark reads as "press me". It is never tappable as a whole. | The day card, settings groups |
| **A display** | Outline and a plain fill. A big one can be raised like a sticker, with tape, since it's too big to read as a button. | The pause clock (teal, after Sukoon's) |
| **A label, count or status** | Flat, tinted, **no outline**: always `Badge` | «٦ من ٢١», «رمضان بعد ٩ أيام», the pause's lock |
| **Step pills** (after Sukoon's) | Outlined capsules with a coloured dot or icon at the start, **no raised edge**. Smaller than buttons, and never full width alone. | The pause steps «هدوء / وضوء / صلاة» |
| **A note** | **Dashed** outline, flat | «يُقفل ٣ تطبيقات أثناء صلاتك» |
| **Decoration** | Flat. Icon tiles have an outline, never the edge, and are **neutral** (plaster, ink glyph) unless their colour means something (lilac: Plus). | Icon tiles |
| **No lone glyphs** | A bare icon standing on its own in a header reads as a button. Put an icon in a tile, on a button, or beside its words, or leave it out. | The pause header had a clap icon; removed |

Illustrations stay in their own places: the house on Home, the prayer minis, the pause card and the paywall's hero (all `SkyPainting`, so at a prayer's time they match exactly), the family's courtyard and the Last Ten trail. They are not used as backgrounds behind other numbers or controls; the one exception is the Last Ten trail, whose numbered nights are its subject.

## Dark theme

The night theme is its own design, written up with its research in `DARK.md`. In short:
- Surfaces are the Isha painting's moonlit plaster (low-chroma slate), never violet. Depth comes from lighter faces: page `paper` < `sheet` < `card` < `raised`.
- **Only pressable things have a step at night.** Containers and displays are a lighter face with a quiet outline (`edge`). `StickerCard` drops its step in the dark by itself.
- Coloured controls are outlined in `fill.edgeShade` (a slightly deeper shade) and stand on `fill.stepShade` (a much deeper one), so the face and the step read as two parts. By day both are ink.
- Anything you set or fill in must be seen when it's empty: empty tick rings, radios and dashed days use `controlEdge` (3:1 or more on cards).
- Soft fills turn deep at night, so text on them is `Palette.ink`, never `onAccent`. A count on soft saffron is `onSaffronSoft`. Icon tiles are neutral (plaster with `ink`), or a solid meaningful colour with `onAccent`, never a soft fill.
- Anything that sits on a raised edge has an opaque fill.
