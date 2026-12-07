# Brief v9b: one consistent sun across the prayer minis (gpt-image via Codex)

The five prayer minis in `gpt/v9/` are finished and approved, except for the sun:
- it changes size between them (small at Dhuhr, very large at Maghrib);
- it jumps from side to side.

The sun should be **the same small disc** in every image and should travel **one way across the sky, from right to left**, as the day goes on.

Edit **only the sun** (and its soft glow) in these three images with the built-in image generation tool, using each file as the input image. Keep everything else exactly as it is: the sky colours and clouds, the rooftops, the light on the walls, the texture and the framing. Overwrite each file in place.

## The sun in each
In all three, the sun is the same size: a soft, warm disc about **6% of the image width** across (about 60 px on 1024), with a gentle glow around it of no more than about 3 times its size. Painted like the rest, not a hard vector circle.

1. `gpt/v9/sky-dhuhr.png` (noon): the sun is **high**, near the top, slightly right of centre (centre at about x 60%, y 14%). Pale warm white. Remove any other sun.
2. `gpt/v9/sky-asr.png` (afternoon): the sun is **lower and on the left side**, about halfway down the sky (centre at about x 22%, y 45%). Warm golden. Remove any other sun.
3. `gpt/v9/sky-maghrib.png` (sunset): the sun is **setting at the far left**, half hidden behind the rooftops at the horizon (centre at about x 14%, on the roofline). It is the **same small size**, not a big half-disc, and warm orange. Remove the old large setting sun from the middle. Fill the place where it was with the same sky and glow so nothing looks patched.

Don't touch `sky-fajr.png` (no sun) or `sky-isha.png` (crescent moon).

## Rules
- No text, letters, numbers or calligraphy.
- No people.
- No mosque, dome or minaret.
- No new objects.

After each edit, open the three side by side and check that the sun is the same size in all three and that the positions run right (Dhuhr) → left (Asr) → far left setting (Maghrib). Regenerate if not, up to 2 retries. Print each file's pixel size when done (keep 1024×1024) and say anything that doesn't fully meet the brief.
