# The night theme

Hamza, 11 Dec 2026: "the dark theme looks really bad, it needs a complete revamp. DO your research and run it through some critiques."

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
