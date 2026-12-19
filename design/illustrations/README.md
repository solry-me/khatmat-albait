# Illustrations

**The current set is in `gpt/`.** It was made with OpenAI's gpt-image through Codex, on the owner's paid ChatGPT plan, from the brief in `gpt-brief.md`. To regenerate:

```
CODEX_HOME=~/.codex-images codex exec --skip-git-repo-check "Follow the brief in design/illustrations/gpt-brief.md ..."
```

The `~/.codex-images` folder is signed into the paid plan. The default `~/.codex` is a free account, which has no image tool.

**`raw/` is the older FLUX.1 [schnell] set** (Cloudflare Workers AI, free tier). It's a fallback for any name that's missing from `gpt/`.

`scripts/build_illustrations.py` cuts and compresses either set into `App/Resources/Assets.xcassets/Illustrations`, and also writes the app icon: since 17 Dec 2026 from `gpt/v27/icon-c2.png` (light) and `gpt/v27/icon-dark.png` (dark; the tinted one is derived from it), see `gpt-brief-v27-app-icon.md`; before that from `gpt/app-icon.png` (the painted door).

- `raw/` holds the original 1024×1024 outputs. Keep them so the assets can be rebuilt.
- `scripts/gen_art.sh` appends one shared style suffix to every prompt:
  > Flat editorial vector illustration with subtle paper grain texture, warm limited palette of sand beige, clay brown, terracotta red, deep indigo blue, saffron yellow and muted palm green, soft gentle shading, clean simple shapes, Saudi Najdi heritage aesthetic, calm and dignified, no text, no letters, no writing.

## Rules
- **Never show readable or fake text on a mushaf.** The model draws gibberish "Arabic" on open books, so mushaf scenes always use a **closed** book. Check every new image for this.
- **Faces:** the model draws simple faces even when asked not to. That's acceptable (Sukoon uses faces too), but keep them modest and simple.
- **Reject:** mosque-dome clichés, logos, and any visible letters.

## What's used where
| Asset | Used on |
|---|---|
| door-closed | Home (wird not done), welcome, the start of the completion screen |
| door-open | Home (wird done), completion |
| house-roof + window | The circle house: 30 windows, one per juz |
| avatar-* | Circle members (picked when creating or joining) |
| sky-* | Prayer steps on Home and the onboarding plan |
| scene-rehal / town / reminder / night | Onboarding: goal / location / notifications / Plus |
| scene-family | Empty circle state |
| scene-lastten (v13 b) | Last ten nights: a closed mushaf on the roof's parapet under the night sky |
| scene-eid | Eid and Shawwal card |
| scene-night | Paywall |
