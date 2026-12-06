# Illustration brief v2: art composed WITH the layout (gpt-image via Codex)

Use the built-in image generation tool. Save every final PNG into the folder `gpt/` next to this file, using the exact filenames below. After each image, open it and check it against the rules and the layout notes. Regenerate if it breaks one, up to 2 retries per image.

**Style:** read `gpt-brief.md` in this folder first and follow its whole "One consistent style for EVERY image" section and its "Absolute rules" section. Match the existing images in `gpt/` exactly in style, brushwork, palette and character design. In particular, look at `gpt/door-closed.png`, `gpt/door-open.png`, `gpt/window.png` and `gpt/scene-rehal.png`, and pass them as reference images if the tool allows.

## Why v2
In v1 the paintings were placed in the app as rectangles above the interface, and that looks pasted in. This time every image is made for a **specific place in the layout**:
- Some are **full-bleed scenes** with deliberate empty space where the app puts text, and a bottom edge that melts into the app's background colour.
- The rest are **cut-out objects** on a transparent background that sit directly on the page or overlap a card edge, like a sticker or a hanging lantern.

## Absolute rules (repeat)
- **NO text anywhere:** no letters, numbers, signatures, calligraphy or verses.
- **A mushaf is ALWAYS CLOSED:** a plain dark green or brown cover with a simple gold geometric border.
- No mosque domes, no crescent-on-dome, no logos.
- **For cut-outs:** a truly transparent background (alpha), no frame, no vignette box, no floor plane extending to the edges. A small soft contact shadow directly under the object is fine. If transparency is impossible, use a perfectly flat #F3E9D7 background with nothing else on it.

## A. Full-bleed home hero (portrait 1024×1536)
These sit at the very top of the home screen, edge to edge, behind the status bar and the date title. **Layout map, top to bottom:**
- **0–36%: empty sky.** No objects, no birds, no palm fronds. Very calm and low-contrast, because dark text is overlaid here in daylight versions and light text in night versions.
- **36–82%: a full-width Najdi mud-plaster wall seen straight on.** It has:
  - a zigzag crenellated parapet along its top edge (at about 36–40%)
  - three wooden beam ends
  - the painted double door at horizontal centre, about 30% of the image width
  - small triangular vents
  - one potted palm or plant at the far left, and a small Sadu cushion at the far right against the wall
  - the wall continuing beyond both image edges
- **82–100%: flat ground.** Plain and evenly lit, with only a soft shadow from the wall, so the app can fade it into the background colour. Daylight ground is close to #F3E9D7; night ground is close to #14172A.

Make all four with **IDENTICAL framing**: same wall, door position, parapet height and props. Generate `hero-day-closed.png` first, then use it as the reference image for the other three, changing only what is listed:
1. `hero-day-closed.png`: soft early-morning light. The sky is a gentle gradient from very pale blue at the top to warm cream near the parapet. The door is closed.
2. `hero-day-open.png`: the same scene, but both door leaves are swung open inward. Inside is a warm glowing majlis glimpse: a Sadu cushion, a carved rehal with a CLOSED green mushaf, a brass lantern. Golden light spills onto the ground in front.
3. `hero-night-closed.png`: the same scene at night. The sky is deep indigo (#1C2340) with a few tiny stars and no moon in the top 36%. The wall is lit softly by one brass lantern hung beside the door. The ground is dark blue-black. The door is closed.
4. `hero-night-open.png`: the night scene with the door open and warm light pouring out.

## B. House windows (square 1024×1024, transparent background)
Thirty of these are laid out in a grid on the painted plaster wall of the family house, one per juz. The app writes the juz number in the lower middle of each window, so keep a calm, plain area there. Both must have identical size, shape and framing so they can swap.
5. `window-dark.png`: a small Najdi window, front view, centred, filling about 85% of the canvas. Rectangular with a pointed triangular top and a thin dark wooden frame. Closed wooden shutters in muted teal-blue with a simple painted chevron. No light inside.
6. `window-lit.png`: the IDENTICAL window with the shutters open and a warm golden lamplight glow filling it. Use `gpt/window.png` as the style reference.
7. `wall-plaster.png` (square 1024×1024, full bleed, NOT transparent): a seamless, evenly lit texture of sand-coloured Najdi mud plaster (#E5B06A to #E8C48A), with subtle hand-trowelled texture and no objects, cracks or shadows. It must tile.

## C. Cut-outs (square 1024×1024, transparent background, no ground plane)
8. `cut-door-ajar.png`: a short section of sand plaster wall with the painted Najdi double door slightly ajar and a bright vertical sliver of golden light. The wall section has a crenellated top and ends cleanly on both sides like a stage flat. Used for the welcome screen, sitting on the page.
9. `cut-rehal.png`: a carved wooden rehal holding a CLOSED green mushaf, with a small brass dallah and a small plate of dates beside it on a small folded Sadu cloth. A compact still-life group, viewed slightly from above.
10. `cut-lantern-hanging.png`: an ornate brass lantern glowing warm, hanging from a thin chain that runs straight up and off the top edge of the canvas. The lantern sits in the lower 70%. The app hangs it from the top edge of a card.
11. `cut-town.png`: a small cluster of 3–4 Najdi mud houses with crenellated parapets and two palm trees on a gentle sand mound. A compact island-like group whose base fades softly to nothing, with no horizon line.
12. `cut-family.png`: the father, mother, son and daughter (character designs as in the style brief) sitting together on one Sadu rug, each holding a CLOSED mushaf, with a small brass lantern beside them. The rug defines the base; nothing else around them.
13. `cut-house.png`: a single small Najdi mud house, front view, with a crenellated parapet, a painted door and three warm lit windows, plus one palm tree behind it. It will peek over the top edge of a card, so the bottom of the house can be cut straight horizontally.
14. `cut-eid.png`: a joyful small group of a plate of dates, a wrapped gift with a ribbon and a small hanging paper lantern in Sadu colours. Compact.

## When done
Print a list of files written with their pixel sizes and whether each truly has a transparent background (check the PNG alpha channel with Python if you can). Note any image that doesn't fully meet the brief.
