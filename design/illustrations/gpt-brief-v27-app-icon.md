# v27: an app icon drawn from Home's own house

The current icon (`gpt/app-icon.png`, Dec 7) is a richly painted Najdi double door with zigzag
bands and a glowing seam. It predates the v10 house paintings: its door, colours and detail are
nothing like Home's plain plank doors and soft moonlit plaster, so the icon and the app read as two
products. The icon should be the house the user sees every day on Home, at its most recognisable
moment: **Isha, the family home, three small vents lit warm in a moonlit wall.**

Reference for everything (style, palette, light, brushwork): `gpt/v10/aligned/house-isha.png`.
Pass it as the input image. Square 1024x1024, full bleed (iOS rounds the corners: keep everything
important inside the central 80%). No text, letters, numbers, border, frame or rounded corners.

## Candidate A: the tower (save as `gpt/v27/icon-a-tower.png`)

One of Home's towers, front-on, filling most of the square: the stepped parapet (الشرفات) against
the deep navy night sky with a few faint stars at the top; three round wooden pegs below the
parapet; **the triangle of three small vents glowing warm** (the only warm light, exactly as Home's
Isha vents); below them the closed plank door under its wooden lintel. The tower's foot and a thin
band of ground at the bottom edge. The low walls on either side may just show at the left and right
edges. A small thin crescent moon high in the sky to one side is allowed (one, simple, pale).
Moonlit cool plaster, soft and low in contrast, painted exactly like Home.

## Candidate B: the lit vents (save as `gpt/v27/icon-b-vents.png`)

A close view of the same moonlit wall: the stepped parapet across the top quarter against the navy
sky, a row of three round wooden pegs below it, and in the centre, large and clear, **the triangle
of three vents glowing warm** as at Home's Isha. No door. Plain soft plaster around them. Simple,
bold shapes that still read at 60 pixels.

## Rules for both

- Home's level of detail: simple shapes, soft edges, the same plaster texture and brushwork.
- The only warm light is the vents' glow; no lanterns, no flame, no doorway glow, no open door.
- Logic: we stand in the street outside the house at night; the vents glow because lamps are lit in
  the rooms behind them; the door is closed because the family is home.

## Candidate C: the tower at Maghrib (save as `gpt/v27/icon-c-maghrib.png`)

A and B came out muted grey-blue: at 40-60 pixels on a Home Screen they read as murky next to the
current bold door. C uses Home's warmest moment instead, iftar: reference `gpt/v10/aligned/house-maghrib.png`.

The same single tower as A, front-on and filling most of the square: warm golden plaster lit by the
last of the sun, the stepped parapet crisp against the dusk sky (deep violet at the top, glowing
orange-red at the horizon behind the tower's shoulders), three round wooden pegs, the triangle of three
vents (dark, as in Home's Maghrib frame), the closed plank door under its lintel, a thin band of
ground. **A thin new crescent moon** low in the sky to one side of the tower: the sighting of the
Ramadan moon. A few faint stars high up. Bold, simple shapes and strong warm/cool contrast so the
tower's silhouette reads at 40 pixels. Same brushwork and detail level as Home.

## Review (Codex, 17 Dec): C wins; refine it as C2 (`gpt/v27/icon-c2.png`)

Ranking C > current door > A. C's golden silhouette survives both wallpapers at 40 px and its colours
are iftar; the door could be a heritage or interiors app and promises a different house from Home's;
A's blue-grey plaster vanishes on a dark wallpaper. Edits taken: a wider tower (about 57% of the
width); a crescent 35% larger, with a thicker lit edge, lying like a boat as a young crescent does
after sunset in Najd (lit along its lower edge, horns up, tilted slightly toward where the sun set);
less orange saturation with Home's softer sandy highlights; softer beam shadows, keeping the warm
rim light along the parapet. Edit declined: "an amber glow beneath the door" (no light from any
doorway; the vents stay dark at Maghrib, as Home's).

Dark appearance (`gpt/v27/icon-dark.png`): C2's exact composition at Isha, Home's moonlit palette with
slightly brighter blue-grey plaster, the three vents lit warm, the crescent kept. Tinted: a greyscale
derived from the dark variant (light tower on a dark sky).
