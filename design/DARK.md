# The night theme

## v6, 23 Dec 2026: black and warm charcoal (current)

The owner, of v5's navy: "i dont like the dark theme color pallete can you rethink it", in the same message as praise for the sunset Home, where the painting "extends ... down to the black background and it looks great". Every night he has disliked leaned blue: violet (v3), slate (v4), navy (v5). A blue surface competes with the paintings, which are orange at sunset, lamplit in the majlis and navy only in the sky at Isha.

So the interface has no hue of its own. The page is black, the cards are charcoal with a little warmth, and the painting brings the colour: its ground falls to the black (GLASS.md) and the frosted cards take its tone as it passes behind them. Four palettes were mocked on the real paintings (navy, black and warm charcoal, umber, neutral graphite) over the sunset, Isha, the majlis and a settings page. Umber read as mud on the plain screens and graphite as any app; black with warm charcoal sat with all four.

| Role | Token | v6 |
|---|---|---|
| Page, the mushaf's night page, always-night sheets | `night`, `paper`, `pageNight` | `#0B0A0A` |
| Cards / a second action / a raised face | `card`, `plainCardNight` / `control` / `raised` | `#1E1B1A` / `#37322E` / `#2B2725` |
| Frosted card milk | `frost` | `#2A2624` at 36% |
| Lines / outlines / empty controls | `line` / `edge` / `controlEdge` | `#2E2A27` / `#423C37` / `#9A9087` |
| Text | `ink` / `ink2` / `ink3` | `#F6EFE4` / `#D6CFC5` / `#B3AAA0` (15.0 / 11.1 / 7.5:1 on a plain card; `ink2` 4.6:1 or better on a frosted one with the light behind it) |
| Done | `palm` / `palmSoft` | `#86C79A` / `#1E3227` |
| Light, the main action | `saffron` / `saffronSoft` | `#E6AE52` / `#3B301D` |

Everything below is history.

## v5, 17 Dec 2026: moonlit navy glass

The owner, 17 Dec 2026: "I wish you can change the dark theme, I don't like the color palette for it." He loves the night backdrop's immersive gradients, so the surfaces changed, not the sky.

Four palettes were shot side by side on Home, Family, Settings and Last Ten (`preview/r41` in the private folder): A, v4's slate (below); B, neutral charcoal glass; C, midnight blue; D, warm umber. A Codex critique ranked C, B, A, D. C is the most immersive, because the painting's sky flows into the cards. A read dusty and opaque, with a washed-out green. B was clean but could be any finance app. D's brown clashed with the moonlit sky. C was then pulled from about 224° to about 216°, so it can never read violet (the v3 complaint below).

| Role | Token | v5 |
|---|---|---|
| Page, the backdrop's foot, always-night sheets | `paper`, `night` | `#0B111C` |
| Sheets | `sheet` | `#131C2B` |
| Cards / pressable faces / neutral fills | `card` / `raised` / `plaster` | `#1C2738` / `#263347` / `#223044` |
| Frosted card milk | `frost` | `#22324C` at 50% |
| Night veil over the sky wash | (SkyBackdrop) | `#070C16` at 28% |
| Lines / outlines / empty controls | `line` / `edge` / `controlEdge` | `#2A374A` / `#3A4A60` / `#8798B0` |
| Text | `ink` / `ink2` / `ink3` | `#F5EDDF` / `#C6C3BD` / `#A3A19C` |
| Done | `palm` / `palmSoft` | `#80C5A1` / `#1A3430` |
| Light, the main action | `saffron` | `#E2AD55` |

The rest of this file is the v4 history.


The owner, 11 Dec 2026: "the dark theme looks really bad, it needs a complete revamp. DO your research and run it through some critiques."

The night theme is not optional polish. Home turns to it by itself after Maghrib, so every user sees it every evening of Ramadan (Taraweeh, suhoor). It has to be as good as the day.

## What was wrong (two independent critiques, measured on the v21 screenshots)
1. **Violet, not night.** The surfaces sat at about 233° hue and got *more* saturated as they got lighter: page `#131524`, card `#222644`, outline `#3A4170`. The Isha painting the UI sits under is about 218°, and its plaster is low-chroma (`#353D4E`). The UI read as "a violet dashboard pasted over a Najdi house".
2. **Steps on things you can't press.** The day card, settings groups, the plan summary and the pause card all stood on a hard step. At night the step (`#07080F`, 1.10:1 on the page) vanished, while the bright periwinkle outline remained. The result was wireframes, and no cue for what is pressable.
3. **Saffron glared, and was everywhere.** `#F0B446` reached 9.8:1 on the page, at full strength on the main button, the streak tile, the tab, the record's ten lit days and the lock card all at once.
4. **Invisible states.** Dark glyphs sat on dark soft tiles (1.5:1 in settings). Empty radio rings measured 1.67:1 and the selected option only 1.36:1 from the others. The selected option was a muddy brown fill.
5. **The faintest text was too faint** (`ink3` 3.5:1 on cards) for future dates and footnotes.

## What the references do (research)
- **Apple HIG, Dark Mode:** base vs **elevated** backgrounds, with sheets lighter than the page; aim for 7:1 on small custom text; colours that work in light look too bright or saturated on dark, so use adjusted variants. https://developer.apple.com/design/human-interface-guidelines/dark-mode
- **Material, dark theme:** no pure black; elevation by lighter surfaces, because shadows don't read in the dark; desaturated accents. https://github.com/material-components/material-components-android/blob/master/docs/theming/Dark.md
- **Duolingo** (the closest tactile reference): low-chroma blue-grey surfaces (about `#131F24` page, `#202F36` cards, `#37464F` edges). The chunky 3D buttons keep a **face and a separate darker step**, and selection is an outline colour, not a muddy fill.
- **Headspace and Calm (sleep):** the artwork owns the vivid colour; the controls around it are quiet and few.
- **Pillars and Hallow** (prayer apps): deep night grounds, with warm colour kept for completion and the one thing that matters.

## The palette (`App/Design/Theme.swift`)
The story: **the same house after dark.**
- Surfaces are its moonlit plaster.
- The page is the night sky.
- Text is the cream of the daytime paper.
- The warm accents are the lamplight in the vents: matte, not lemon.

| Role | Token | Night |
|---|---|---|
| Page (= Home's night page, the night sky) | `paper` | `#141A22` |
| Sheets (elevated) | `sheet` | `#19202A` |
| Cards, panels | `card` | `#232D38` |
| Pressable neutral faces | `raised` | `#2E3946` |
| Neutral fills (icon tiles, a paused day) | `plaster` | `#2C3541` |
| Text | `ink` / `ink2` / `ink3` | `#F3EADB` / `#C4BCB0` / `#9C968D` (14.7 / 9.3 / 6.0:1 on page; 12.0 / 7.6 / 4.9:1 on cards) |
| Dividers | `line` | `#343E4A` |
| Card outlines | `edge` | `#45505D` (quiet) |
| Empty rings, radios, dashed days | `controlEdge` | `#8693A0` (4.6:1 on cards) |
| Step under a raised control | `lift`, `fill.stepShade` | `#0A0E13`, or 0.5× the fill |
| Outline of a coloured control | `fill.edgeShade` | 0.78× the fill |
| Light, the streak, the main action | `saffron` | `#DCA54C` (8.1:1 on page, down from 9.4) |
| Done | `palm` / `palmSoft` | `#8FB89A` / `#25362C` |
| Getting out (back, close) | `sky` | `#93B5C3` |
| Plus | `lilac` | `#B3A3D0` |

Dark text (`onAccent`) on every solid accent is 5.5:1 or more.

## Rules
- Only pressable things have a step at night. Containers and displays are a lighter face and a quiet outline (`StickerCard` drops its step in the dark).
- A chosen option is soft saffron **with a saffron outline**. The outline says "chosen", not a step or a muddy fill.
- Icon tiles are neutral (plaster with `ink`) unless their colour means something (lilac: Plus). Never a soft fill.
- Empty states of things you set use `controlEdge`.
- Home's night page is the night `paper`, and the Isha painting's ground is moonlit, so the painting melts into the page.

## Still to check on a real phone
Low brightness, Increase Contrast, and the Isha tile at small size. Screenshots establish contrast; comfort needs a device.
