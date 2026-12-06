# Illustrations

All illustrations were generated with **FLUX.1 [schnell]** (Apache-2.0, so outputs can be used commercially) on Cloudflare Workers AI's free tier. They were then cut and compressed into `App/Resources/Assets.xcassets/Illustrations` by `scripts/build_illustrations.py`.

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
| scene-lastten | Last ten nights |
| scene-eid | Eid and Shawwal card |
| scene-night | Paywall |
