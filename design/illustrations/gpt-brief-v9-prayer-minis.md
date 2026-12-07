# Brief v9: prayer minis, made consistent with the app (gpt-image via Codex)

The app has five small square paintings, one per prayer: `gpt/sky-fajr.png`, `gpt/sky-dhuhr.png`, `gpt/sky-asr.png`, `gpt/sky-maghrib.png`, `gpt/sky-isha.png`. They show Najdi rooftops under that prayer's sky. Their compositions are good: the same rooftops in every one, and the sun or moon placed to show the time. But their colours and finish don't match the rest of the app. The Dhuhr sky is a saturated cobalt blue with cartoon clouds, and the Maghrib sky is a hot red. The app's main paintings (`gpt/hero-*-closed.png`) are softer, warmer and more muted, with a visible plaster texture.

Repaint each mini so it sits naturally beside its matching hero painting. Use the built-in image generation tool, editing each mini with its hero passed as the style and colour reference:

| Mini (input to edit) | Matching hero (style and colour reference) | Save as |
|---|---|---|
| `gpt/sky-fajr.png` | `gpt/hero-dawn-closed.png` | `gpt/v9/sky-fajr.png` |
| `gpt/sky-dhuhr.png` | `gpt/hero-day-closed.png` | `gpt/v9/sky-dhuhr.png` |
| `gpt/sky-asr.png` | `gpt/hero-golden-closed.png` | `gpt/v9/sky-asr.png` |
| `gpt/sky-maghrib.png` | `gpt/hero-sunset-closed.png` | `gpt/v9/sky-maghrib.png` |
| `gpt/sky-isha.png` | `gpt/hero-night-closed.png` | `gpt/v9/sky-isha.png` |

## Keep from the mini (exactly)
- The square format: 1024×1024 output.
- The rooftop skyline along the bottom quarter: the same buildings, towers, crenellations, triangle vents and doors, in the same positions in all five.
- Where the sun or moon sits, because that is what tells the prayer time:
  - no disc at Fajr;
  - a small sun high up at Dhuhr;
  - a low sun on the left at Asr;
  - the sun half-set on the horizon at Maghrib;
  - a thin crescent at Isha.
- The one lit window at Isha.

## Take from the hero
- The sky's exact colours and gradient for that time of day, which are muted and painterly:
  - Fajr: indigo-violet into a pink glow.
  - Dhuhr: a pale, soft powder blue, never cobalt or saturated. Only one or two faint, soft clouds, not cartoon puffs.
  - Asr: warm apricot-gold.
  - Maghrib: deep plum and violet into a warm orange horizon, not a hot red.
  - Isha: deep navy with small faint stars.
- The wall colour, the rough plaster texture and the soft light on the mud walls, lit the same way as the hero at that hour.
- The same warm hand-painted gouache-and-oil storybook finish, with soft brush texture and fine canvas grain.

## Rules
- No text, letters, numbers or calligraphy.
- No people.
- No mosque, dome or minaret.
- No new objects.
- The five must look like one set: the same skyline and the same finish, with only the light and the sky changing.

After each image, open it and compare it side by side with its hero and with the other minis already made. Regenerate if the colours still clash or the skyline drifted, up to 2 retries. When done, print each file's pixel size and say anything that doesn't fully meet the brief.
