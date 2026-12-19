# Brief v17: the family tab's own painting, the courtyard where the family reads

The owner (15 Dec 2026) said the family screen could be better "in terms of layout and illustration". Right now it reuses Home's house front. The family tab needs its own picture: **inside the same house, the courtyard (الحوش) where the family sits together to read**: a circle of floor cushions around a mushaf on its stand. It says "our family's Qur'an circle" (حلقة).

Use the built-in image generation tool to **generate** frame A, then make frame B by **editing A** so that only the light and the sky change.

## Reference for style (open these first)

- `design/illustrations/gpt/v10/aligned/house-asr.png` and `design/illustrations/gpt/v10/aligned/house-isha.png`: Home's house in the afternoon and at night. Match their hand-painted finish, soft brush texture, canvas grain and palettes exactly. The courtyard is **inside this same house**: the same pale mud plaster, crenellated parapets, small triangular vents and plain dark wooden doors.

## The picture (square)

Seen from inside the courtyard, at standing eye height, looking at its back wall:

- **Top 32% of the frame: open sky only**, with nothing in it (no palm fronds, no wall tops, no birds). The app puts the family's name and a button there.
- **The back wall** of the courtyard runs across the whole width, its crenellated top at about 35–40% of the height and its foot at about 68%. One plain wooden door in it, slightly off centre to the left, closed. Two or three small triangular vents. Keep the wall plain and calm.
- **One palm tree** stands in the courtyard at the far left, its trunk partly cut by the left edge and its crown at about 33–50% of the height, not reaching above 30%.
- **On the ground in the middle**, at about 60–80% of the height: a **sadu-pattern rug** (muted red, cream, dark brown), with **five or six low floor cushions in a loose circle** around a **carved wooden rehal holding a closed mushaf** at the centre. Nobody is sitting: the cushions wait for the family.
- **Bottom 15%**: plain packed-earth ground, quiet, because the app's cards cover it.

**A, `family-courtyard-asr.png`:** late afternoon (Asr), warm golden light from the right, long soft shadows to the left, a pale warm sky. Same light as `house-asr.png`.

**B, `family-courtyard-isha.png`:** edit A into night (Isha): deep slate-indigo sky with fine sparse stars, cool moonlight on the plaster and rug, as in `house-isha.png`. Everything else stays in exactly the same place. The night is lit by the moon only.

## Must not appear

- No people or animals.
- No lanterns, lamps, candles, torches, fire or glowing windows.
- No sun or moon disc in the sky (the app draws its own sun and moon). Light comes from them off-frame.
- No text, letters, numbers or calligraphy.
- No mosque, dome or minaret.

## Format

- Square, **1024×1024**, PNG.
- Save in `design/illustrations/gpt/v17/` with the names above.

## Checks (regenerate up to 2 times)

- Regenerate A if anything stands in the top 32% of the sky, if the cushions don't read as a circle around the rehal, or if the style looks vector, 3D or photographic instead of hand-painted.
- Regenerate B if anything moved, appeared or disappeared compared with A (other than light, shadows and sky), or if there is a second light source.
- Print each file's pixel size and list anything that doesn't fully meet the brief. Don't modify any other files.

## Follow-up: the other three prayer times (same day)

Home's house follows the real time of day through five frames, one per prayer. The courtyard should too, so the family tab shows the same hour as Home.

Use the built-in image generation tool to **edit** `design/illustrations/gpt/v17/family-courtyard-asr.png` three times, changing **only the light and the sky**, exactly as Home's house changes between its frames. Match each one to the light of Home's frame of the same name in `design/illustrations/gpt/v10/aligned/`:

- `family-courtyard-fajr.png`: first light before sunrise, as in `house-fajr.png`: a deep blue-violet sky brightening to a pale band at the horizon, cool and dim plaster, no direct sunlight.
- `family-courtyard-dhuhr.png`: midday, as in `house-dhuhr.png`: a clear pale-blue sky, bright neutral light from high above, short shadows straight under the cushions and the palm.
- `family-courtyard-maghrib.png`: sunset, as in `house-maghrib.png`: an orange-to-violet sky, warm low light from the right, the plaster glowing, long shadows.

Everything else stays exactly where it is in the Asr frame (wall, door, vents, palm, rug, cushions, rehal, mushaf). No sun or moon disc, no people, no lamps, no text. Save each at 1024×1024 in `design/illustrations/gpt/v17/`. Regenerate a frame (up to 2 times) if anything moved, appeared or disappeared. Print the sizes. Don't modify any other files.
