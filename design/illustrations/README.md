# Illustrations

The pictures in `gpt/` were made with OpenAI's gpt-image through Codex, on the owner's paid ChatGPT plan, most sets from the brief of the same number (`gpt-brief-v*.md`). To make one:

```
CODEX_HOME=~/.codex-images codex exec --skip-git-repo-check "Follow the brief in design/illustrations/gpt-brief-v28-majlis-inside.md ..."
```

The `~/.codex-images` folder is signed into the paid plan. The default `~/.codex` is a free account, which has no image tool.

`scripts/build_illustrations.py` cuts and compresses them into `App/Resources/Assets.xcassets/Illustrations` and writes the app icon. Keep the originals, so the assets can be rebuilt. `raw/` holds what is left of the first set of all (FLUX.1 schnell, `scripts/gen_art.sh`): nothing is built from it any more.

## Rules
- **Never show readable or fake text on a mushaf.** The model draws gibberish "Arabic" on open books, so mushaf scenes always use a **closed** book. Check every new image for this.
- **Reject:** mosque-dome clichés, logos, and any visible letters.
- Every painting belongs to the same world as Home's house and makes sense from where the viewer stands (`design/CONSISTENCY.md`).

## What's used where
| Asset | Source | Used on |
|---|---|---|
| `scene-house-*`, `-open` | v37 (`reference-*`, the owner's own) and v38 for the other hours' light, `scripts/build_village.py` | Home, the prayers' small skies, the pause, the welcome, the completion, the widgets |
| `window-dark-1` to `-3` | `scripts/build_village.py` | Home at Isha: a window lights with each third read |
| `scene-majlis-*`, `scene-majlis-above-*` | v38 (`in/majlis-layin`, `majlis-asr`), `scripts/build_village.py`, `build_ceiling.py` | The family tab |
| `afternoon` and `glow` frames of both | `scripts/build_sky_between.py` | The hours between Dhuhr, Asr and Maghrib |
| `scene-lastten`, `scene-lastten-lit` | v37 (`lastten`) over v15's path | The last ten nights |
| `scene-lane-night`, `-evening` | v37 (`reference-*`, the owner's own) | The pages that offer Plus |
| `glyph-qiyam`, `-dua`, `-sadaqah` | v22, `scripts/build_glyphs.py` | The last ten nights' deeds |
| `avatar-*` | `gpt/` | The six faces |
| `sprite-sun` | v10 | The sun over the house |
| App icon, the lock screen's icon | v30 (`icon2-clay`, `icon2-night`; the tinted one is made from the dark one) | The Home Screen; a locked app |
