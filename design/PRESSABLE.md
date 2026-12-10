# What you can press, and what you can't

Sukoon's cards and labels look alike, so you can't always tell what's clickable (Hamza, 8 Dec 2026). Then the same raised look got overused here: "these should just be flat buttons". So:

**The raised look (an ink edge underneath) is for the few things that act:**
- the main button on a screen;
- the back tile;
- the prayer tiles;
- the round header buttons;
- the streak chip.

**Everything else that you press is flat. Everything you can't press is flat too, but has no outline, or a dashed one.**

| What it is | How it looks | Examples |
|---|---|---|
| **Main action** | Raised: a coloured face, a 2 pt ink outline and a hard ink edge underneath. It presses down. | «بدء الوقفة», «متابعة القراءة», the pray button on Home |
| **Back / close** | Raised coloured rounded square with a chevron (after Sukoon's) | The top of the pause screens and of Settings |
| **Secondary action** | **Flat**: a paper face and an ink outline. It darkens when pressed. | «أنهيتُ صلاتي», «تعديل الاختيار» |
| **A choice among a few** | **Flat** outlined capsules; the chosen one is filled saffron | Pause length, which prayers to read after |
| **A row that opens something** | Flat row ending in ‹ (inside the app) or ↖ (outside) | The reading line, settings rows |
| **A container** | A paper card with an outline (and a raised edge). It is never tappable as a whole. | The day card, settings groups |
| **A display** | Outline and a plain fill. A big one can be raised like a sticker, with tape, since it's too big to read as a button. | The pause clock (teal, after Sukoon's) |
| **A label, count or status** | Flat, tinted, **no outline** | Badges, «٦ / ٢١» |
| **Step and status pills** (after Sukoon's) | Outlined capsules with a coloured dot or icon at the start, **no raised edge**. Smaller than buttons, and never full width alone. | The pause steps «هدوء / وضوء / صلاة», «التطبيقات المقفلة: ٣» |
| **A note** | **Dashed** outline, flat | «يُقفل ٣ تطبيقات أثناء صلاتك» |
| **Decoration** | Flat. Icon tiles have an outline, never the edge. | Icon tiles |

Illustrations stay in their own places: the house on Home, the prayer minis, and the pause card, where the time sits on its own dark label. They are not used as backgrounds behind other numbers or controls. All of these draw the same picture (`SkyPainting`), so at a prayer's time they match exactly.

## Dark theme

- Ink lines at night are slate-indigo (`Palette.edge` dark = #4A507C), not black. Black outlines and edges vanish on a navy page, and the sticker edge is what makes the light theme work.
- Anything that sits on a raised edge has an opaque fill. A see-through fill lets the edge show through as a lavender block.
- Soft fills (`saffronSoft`, `palmSoft`, `blueSoft`, `redSoft`, `plaster`) turn deep at night, so text on them is `Palette.ink`, never `onAccent`. Icon tiles pick their ink from the fill (`Color.readableInk`).
- Text on saffron or cream is `onAccent`, never `edge`.
