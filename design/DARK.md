# The night theme: black and warm charcoal

The night theme is not optional polish. Home turns to it by itself after Maghrib, so every user sees it every evening of Ramadan (Taraweeh, suhoor). It has to be as good as the day.

**The interface has no hue of its own.** The page is black, the cards are charcoal with a little warmth, and the painting brings the colour: its ground falls to the black (GLASS.md) and the clear cards let it through. The owner praised the sunset Home, where the painting "extends ... down to the black background and it looks great" (23 Dec 2026).

**Never a blue night.** He disliked every one: violet, slate, navy ("i dont like the dark theme color pallete can you rethink it"). A blue surface competes with the paintings, which are orange at sunset, lamplit in the majlis and navy only in the sky at Isha. Umber read as mud on the plain screens, and neutral graphite as any app. Before changing a palette, mock it on the real paintings: the sunset, Isha, the majlis and a settings page.

| Role | Token | Night |
|---|---|---|
| Page, the mushaf's night page | `night` | `#0B0A0A` |
| Cards on a plain page | `plainCardNight` | `#1E1B1A` |
| A second action, a chip | `control` | `#37322E` |
| A card on a painted screen | `NightPane` | the hour's light over the ground's own colour gone deep, only as much of it as the small text needs: 18% over Home at Isha, 44% at Maghrib and Fajr, about three quarters in the majlis at sunset |
| Empty controls | `controlEdge` | `#9A9087` |
| Text | `ink` / `ink2` / `ink3` | `#F6EFE4` / `#D6CFC5` / `#B3AAA0` (15.0 / 11.1 / 7.5:1 on a plain card) |
| Done | `palm` / `palmSoft` | `#86C79A` / `#1E3227` |
| Light, the main action | `saffron` | `#E6AE52` |
| Chosen | `saffronSoft` | `#4A443D` |

After changing one, run `python3 -I scripts/contrast.py`.

## Rules
- **Depth comes from lighter faces**, never from an outline or a step: page, then card, then control. (Bright outlines on dark cards looked like wireframes.)
- **Chosen is brighter, not coloured.** A dark amber is brown, so a chosen option is a lighter charcoal with the bare check.
- **Saffron is lamplight**: the main action and the lit path, not five things at once.
- An icon tile is neutral (`well` with `ink`). Soft fills carry `ink`, solid accents carry `onAccent`.
- Anything you set or fill in must be seen when it's empty: `controlEdge`, 3:1 or more on a card.
- Whatever follows the hour also sets the window's own style, or the tab bar and other system pieces stay on the day theme.

## What the references do
- **Apple HIG, Dark Mode:** aim for 7:1 on small custom text; colours that work in light look too bright or saturated on dark, so use adjusted variants. https://developer.apple.com/design/human-interface-guidelines/dark-mode
- **Material, dark theme:** elevation by lighter surfaces, because shadows don't read in the dark; desaturated accents. https://github.com/material-components/material-components-android/blob/master/docs/theming/Dark.md
- **Headspace and Calm (sleep):** the artwork owns the vivid colour; the controls around it are quiet and few.

## Still to check on a real phone
Low brightness, Increase Contrast, and the Isha tile at small size. Screenshots establish contrast; comfort needs a device.
