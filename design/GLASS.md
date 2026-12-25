# Liquid Glass: how the app looks from Dec 2026

The owner, 16 Dec 2026: "I think the app will look better using Apple's Liquid Glass design philosophy. I wanna move away from how Sukoon does it, I feel like we're just copying them too much. The illustrations can stay the same; I even think we can do some cool stuff with them."

This file replaces the sticker language («نجد» v3: ink outlines, hard steps, raised tiles, the paper tray), which came from Sukoon. The paintings, the colour meanings and the words stay. The research behind it:
- Apple's guidance: HIG Materials, Color, Buttons, Tab bars, Toolbars, Sheets and Scroll views; *Adopting Liquid Glass*; *Applying Liquid Glass to custom views*.
- WWDC25: *Meet Liquid Glass*, *Get to know the new design system*, *Build a SwiftUI app with the new design*.
- WWDC26: *Communicate your brand identity on iOS*, *Principles of great design*, *What's new in SwiftUI*.
- Codex's survey of apps that did this well: `research/glass-research-codex.md`.

**How strictly to take it.** The owner, 24 Dec 2026: *"you took my glass comment too strictly, ye i want it glassy just too mach the vibe of liquid glass but chill with it you took it like a strict absolute rule."* The feel of Liquid Glass is the aim: soft light, depth, glass controls that answer the finger. It is not a material every surface must be made of. Where a plain soft card reads better (every screen on the plain page), use the plain soft card. The tables below say what a piece usually is, not what it may never be.

## The sky only under a painting; a plain page everywhere else (owner, 20 Dec 2026)

A wash of sky colour with no painting above it read as a bland peach blur ("some of these blur effects look really bad. Especially when there is no illustration"), and a painted band forced onto Settings looked "meh". From a side-by-side of the same screens the owner chose the plain page: *"yeah looks good with C. Also you dont gotta shove a painting into every screen."*

- **A screen with a painting** carries the painting's own ground down to the page: Home, the family majlis, the welcome, the completion, and Last Ten (its dunes). The owner, 23 Dec 2026: the gradients *"should extend relative to the illustration down to the background color, no whatever this is right now"*; the sunset Home falling to black was the one he liked. So the fall starts where the painting's foot melts, in the colours the painting stands on (seven of them from edge to edge, sampled from it: `GroundTone`; one for the whole width drew a line under the majlis at night, lamplit in the middle and dark at its sides: owner, 25 Dec 2026, "its not smoothly matching the painting in some places"), ends exactly on the page's colour about half a screen lower, and scrolls with the picture, because it is part of it (`GroundFall` inside `HouseScene`, `MajlisScene` and the others). `.paintedPage()` gives the page and turns the cards to clear glass.
- **Every other screen and every sheet** stands on one solid page (`PlainPage` / `.plainPage()`: warm paper `plainPage` by day, black (`night`) after Maghrib), with **opaque cards** (white by day, `plainCardNight` at night, a soft shadow by day, no rim). `paperSheet()` resets `skySurface`, so a sheet over a painted screen is plain too. The prayer pause is plain as well: its painting is three cards on the page (`PausePanes`), so the page has nothing to carry on. **The picture is the clock**: it fills with colour as the pause goes by (owner, 23 Dec 2026: "No point of the painting if its sitting there without a purpose"). **Nothing lies over it**: each card's name and the time left stand under it (a number over a painting is what the owner disliked on 8 Dec).
- **A card stands about six points of lightness off its page**, by day and at night, as Revolut's do (measured on the owner's phone, 23 Dec 2026: theirs CCDCDA under E0E8E7; ours were F2EEE7 under F0E9E1, the same colour). By day the page is `E5DCCD`, cards on it are white, and a card on a painted screen is clear glass with no outline (below).
- **The light breathes** (`breathes()`): the fall under a painting reaches down and comes back over ten seconds, stretched from its top edge so no join moves. Still with Reduce Motion and in Low Power Mode.
- **No painting is added to a screen just to decorate it.** A picture belongs where it means something (the house, the majlis, the trail).
- The mushaf follows its own page theme: `plainPage(dark: night)` and opaque verse cards.

## Glass cards on a painted screen

The owner, 16 Dec 2026: *"make everything take the glassy look. Something like Revolut while keeping the core identity."* Revolut floats its cards on a rich wallpaper; ours is the painting and the ground falling from it.

- **The fall** (`GroundTone.fall`) is worked out in OKLab, so orange reaches cream or black without a grey or muddy middle. By day it eases in and out; at night it darkens early, as light leaves the ground away from the house. The painting's own brush strokes run on over it and die away on the way down (`ground-sand`, `ground-floor`, laid with soft light; scripts/build_grain.py): with the colours matched and the strokes stopping at the painting's last row, the join still showed (owner, 25 Dec 2026: "these gradients don't match the texture of the painting so the fade is a bit not smooth").
- **On a painted screen, every content surface is light laid over the hour's colours** (`FrostedCard` / `.frosted()`; opaque on the plain page, and everywhere with Reduce Transparency): cards, panels, options, fields and deed tiles. It is flat from edge to edge, with **no outline, no shadow, no shine and no blur, and always lighter than what is round it**. That is how Revolut's are made, measured on the owner's phone (25 Dec 2026, "heres what it looks like on revolut, do something like it"): on their profile the page's own colour with 24 of 255 added to each channel, on their home about 62% white. Ours: 62% white by day, and at night 12% of the ground's own colour made light (`PaneLight`). Before that a bright rim made these cards look like another kind than every other screen's ("i had a problem with the outline"), and at night a grey smoke made them darker than the glow round them, like holes in it. **So at night the ground keeps quiet for the words, never the card**: the pools of light are fainter (`GroundLight.strength`), a bright floor falls into shade where the cards begin (`PaneLight.shade`: nothing on Home at Maghrib and Isha, about half in the majlis at sunset), and the painting gives way as cards slide over it (`GivesWay`). The small text holds 4.5:1 at every dark hour, tested. Plus's cards are the same panes (`plusCard`). Settings and every plain page keep opaque cards: "those cards look fine without like the glassy effect". A tint stains the pane when it means something (the reader's teal, a chosen option's saffron, the lock's state).
- **Controls stay real Liquid Glass**: the tab bar, buttons, header controls and chips.

This keeps Apple's rule: only controls use Liquid Glass. A card is a still pane that bends and moves nothing, so a glass control on it is never glass on glass.

Small wells inside a card (a neutral icon tile, a quiet day) are see-through (`Palette.well`), not plaster. Progress tracks use opaque `progressTrack` on a card and `progressTrackOnTeal` on teal to keep the remaining length visible. Faint text (`ink3`) is dark by day, because it sits on glass over colour.

## Text and marks over colour

- **Secondary text straight on a painting's ground is `inkSoft`** (ink at 88% by day), not grey: `ink2` sank to 2.5:1 there. Text-only buttons under the main action are full ink. `ink2` and `ink3` are for text on cards. Small text needs 4.5:1, and meaningful marks (a tracker's empty slot, a chevron) need 3:1.
- **Sentences are ink.** Palm means done and red removes something for good, so an encouraging line, a next step or an error in palm or red reads wrong. An error is `Typo.small` in `inkSoft`, beside what failed. Colour stays on ticks and the main action.
- **"Now" wears no ring.** The current verse is its full ink, the ones after it a little dimmed; the prayer of now is its name in full ink and its pages (owner, 18 Dec 2026: "idk whats with you and the yellow outline on the cards").
- **No glass on the green card.** By day it came out as pale grey discs, the brightest things on the card. Its two tools are cream glyphs on a paler round of the card's own green.
- **A state drawn on content must match the truth**: an app shows its padlock only while the shield holds.
- **A painting at a fixed hour falls from that hour's ground** (the welcome's Asr), like any other.

## The idea: two layers

Apple now builds every screen from two layers. We follow it exactly:

1. **The content layer** is the house in the light of the hour, the majlis, the trail, the cards, the words and the progress. This is where the app's character lives. Apple's brand talk says it in as many words: *"the content layer is the best opportunity to express your brand identity."* Its examples are Gentler Streak (playful illustrations under native navigation) and Moonlitt (an edge-to-edge night sky under small glass controls).
2. **The control layer** is the tab bar, the buttons in a screen's corners and the screen's one main action. These float on **Liquid Glass** over the content, which shows through them and bends in their edges.

**Glass is only for controls.** Apple: *"Don't use Liquid Glass in the content layer."* Cards, the pause clock and the mushaf page are content: they lie on the page (an opaque card, or a clear pane over a painting). **Never glass on glass.**

## The pieces (all in `App/Design`, built from `Glass.swift`)

| Job | Look | Piece |
|---|---|---|
| Moving between the app's places | Apple's tab bar: floating glass, always whole, on a clean page: what scrolls down to it melts away just above (`tabBarScrim`, a `SoftEdge`), so no face or verse shows through or under it. It never shrinks, and it hides in one place only: the mushaf, where reading on sends it and the card away together (`ReadingFocus`, see CONSISTENCY.md; owner, 24 Dec 2026: "something like reading on a Books app"). The tab you're on is the **bright** one (ink by day, ivory at night) on the glass pill; the others are grey. No colour (owner, 23 Dec 2026, of Revolut's: "it looks much better when you dont use the primary color for the selected tab instead use brightness"). iOS 26 ignores every request to dim an unselected tab, so each icon and its name are one picture carrying their own brightness | `TabView` in `KhatmatAlBaitApp`, `TabLabel` |
| A screen's one main action | A capsule of **saffron-stained glass**, dark Baloo words. The glass flexes and lights up under the finger. **One per screen.** | `PrimaryButtonStyle` |
| A second action | Glass capsule, ink words: stained sand (`Palette.control`): clear glass vanished on a white card (owner, 21 Dec 2026: "buttons are a bit hard to see"). With iOS's Increase Contrast the sand is firmer, 3:1 or more, and before iOS 26 the rim is an ink outline | `SecondaryButtonStyle` |
| A choice among a few | Glass capsules of sand, the chosen one stained saffron. Grouped, so the stain slides between them | `ChoiceChipStyle` in a `GlassGroup` |
| Two or three options in settings | Apple's segmented control (its thumb turns to glass as you slide) | `Segments` |
| A switch | Apple's switch, palm when on | `SwitchStyle` |
| Controls in a screen's corner (settings, the streak, back) | Round or capsule **clear glass**, ink glyph, grouped when side by side | `GlassIconButton`, `StreakTile`, `BackTile` |
| A card, a group of rows, a display | **Content**: an opaque card on the plain page (flat light over the painting's ground on a painted screen), rounded, **no outline and no step** | `GroupCard`, `.panel()`, `.frosted()` |
| A chosen option | Soft saffron by day, a brighter charcoal at night, a bare check at the end (no ring), in the same place on every option | `OptionCard` |
| A tile you tap in the content (a prayer, a deed) | Its picture under a clear glass rim (bright top-left, fainter bottom-right, a soft sheen inside); it gives a little when pressed. A prayer's sky is faded until prayed, then lights up; a deed's tile fills palm when done. Nothing on its corner | `PrayerStep` + `glassRim`, `DeedTile` |
| A sheet | Apple's sheet with its handle and swipe to close; no ✕. Its face is the plain page, full height or short: over glass a short one's words sat on whatever was behind it | `paperSheet()` |
| A screen's background | The plain page; under a painting, the painting's own ground falling to that page | `.plainPage()`, `.paintedPage()` + `GroundFall` |

## Rules

- **Tint sparingly.** Colour on glass is for the one main action (saffron) and a choice that's on. Everything else on glass is clear, with ink or cream glyphs. Apple: *"Avoid tinting all your elements. If you want to imbue color into your app, do it in the content layer instead."*
- **The colour meanings stand**: saffron is light, the streak and the main action; palm is done; lilac is Plus. Back is a glass chevron like every system app's.
- **Shapes are concentric.** Controls are capsules or circles. Cards are continuous rounded rectangles (`heroRadius` 28 as wide as the page, `cardRadius` 24 for the small ones), and the tiles inside them are rounder by the padding between.
- **Hierarchy comes from layout, not decoration.** No borders, steps or tape to give a thing weight. If a screen needs one to be understood, the layout is wrong.
- **Content runs edge to edge.** The paintings go behind the status bar and under the tab bar; the glass floats over them.
- **Legibility over paintings.** Text on a painting has a soft shadow in the opposite tone. Glass over a busy painting is the regular kind (never clear). Check dawn, noon and night.
- **Motion is the glass's.** Glass controls react to touch on their own. Groups blend and morph (`GlassGroup`). Nothing bounces for decoration.
- **Older iPhones.** On iOS 18 the same controls sit on a frosted material (`glassSurface` handles it). The deployment target is iOS 18.
- **Accessibility comes free.** Reduce Transparency frosts the glass, Increase Contrast outlines it, Reduce Motion stills it. Don't fight these with custom fills on glass.

## Doing more with the paintings

- **The ground's light is alive (built, 23 Dec 2026).** The owner, of Revolut's glow: "make the gradients a bit dynamic and reactive". Two soft pools of the hour's own colours lie on the fall under a painting, where its light comes from (either side outdoors, under the lantern in the majlis: `GroundLight.places`) (gold and terracotta at Asr, ember and plum at Maghrib, plum and lamplight at Isha, lamplight in the majlis: `GroundLight.pools`). They slide with the phone's tilt and come to rest however it's held (`TiltFilter`); they stay with their painting as the page scrolls (`Depth`); once the painting has scrolled away the fall stays at the top of the screen, paler, so the hour's light never leaves; and they swell warm for two seconds when a prayer is ticked, a page is read or a part of the family's khatmah is done (`GroundGlow.swell`). The cards let it through. The smallest grey text on them must keep 4.5:1 at every hour, at a full tilt and at the top of the swell: measure real screens again whenever the light or the cards' milk changes. The fall itself never moves, and the pools fade before both its ends, so the joins with the painting and the page stay exact. At rest nothing is drawn; off with Reduce Motion and in Low Power Mode.
- **The sky never fades through mud (built, 23 Dec 2026).** Each prayer has its own painting and the app blends neighbours. Orange blended straight into purple is brown, and blue into orange is beige, so two more frames stand between them: `afternoon` (the horizon warms first, under a sky still blue) and `glow` (orange turns through coral to crimson with its richness kept). They're computed from the paintings themselves (`scripts/build_sky_between.py`), for the house and the majlis. The page turns to its night theme when the coral can carry light words, about half an hour before Maghrib (`SkyMoment.dominant`).
- **The house on the Home Screen (built, 23 Dec 2026).** The widgets draw the same `SkyPainting` at the real hour: the words in its sky, a window lit for each third read, the door open once it's done. No sun or moon there, since the words stand in that sky. Medium widgets stand on the plain card with the house as a square picture. The faces live in `Widgets/` and the app shows the same views in Settings, «أدوات الشاشة». After changing the house, run `scripts/build_widget_assets.py`.
- **The lane lights up as you read (built).** At Isha there are lamps behind three windows: the house's own and two neighbours' down the lane. They light in turn as today's reading goes on, a third of the pages each, right to left as Arabic reads. When the reading is done the third lights and the door opens. Home and the pause card show the same house. The dark windows are built offline by `scripts/build_village.py` (`window-dark-1…3`) and drawn by `SkyPainting(lights:)`.
- **Sheets grow out of the control that opens them (built).** The pause from the main button, the record from the streak, Last Ten from its line (`zoomSource` / `zooms`).

- **The sky runs under the glass:** on Home the sky extends behind the status bar and the header's glass, and the tab bar floats over the ground.
