#!/usr/bin/env bash
# Generates illustrations with FLUX.1 [schnell] on Cloudflare Workers AI (free tier: ~35 images/day).
# Run on the agent machine: box keys run cloudflare cloudflare-account -- scripts/gen_art.sh design/illustrations/raw "name=prompt" ...
# Then: python3 -I scripts/build_illustrations.py
# usage: batch.sh <outdir> <name>=<prompt> ...   (runs sequentially; free FLUX.1 schnell)
out=$1; shift
STYLE="Flat editorial vector illustration with subtle paper grain texture, warm limited palette of sand beige, clay brown, terracotta red, deep indigo blue, saffron yellow and muted palm green, soft gentle shading, clean simple shapes, Saudi Najdi heritage aesthetic, calm and dignified, no text, no letters, no writing."
for pair in "$@"; do
  name=${pair%%=*}; prompt=${pair#*=}
  python3 -I -c 'import json,sys; print(json.dumps({"prompt": sys.argv[1], "steps": 8}))' "$prompt $STYLE" > /tmp/gen-art-body-$name.json
  curl -s -X POST "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/ai/run/@cf/black-forest-labs/flux-1-schnell" \
    -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" -H "Content-Type: application/json" --data @/tmp/gen-art-body-$name.json > /tmp/gen-art-resp-$name.json
  python3 -I - "$out/$name.png" "/tmp/gen-art-resp-$name.json" <<'PY'
import json,sys,base64
r=json.load(open(sys.argv[2]))
if 'result' not in r or not r['result'] or 'image' not in r['result']:
    print('ERR', sys.argv[1], json.dumps(r)[:300]); sys.exit(0)
open(sys.argv[1],'wb').write(base64.b64decode(r['result']['image'])); print('ok', sys.argv[1])
PY
done
