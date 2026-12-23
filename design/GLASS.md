# Liquid Glass: how the app looks from Dec 2026

The owner, 16 Dec 2026: "I think the app will look better using Apple's Liquid Glass design philosophy. I wanna move away from how Sukoon does it, I feel like we're just copying them too much. The illustrations can stay the same; I even think we can do some cool stuff with them."

This file replaces the sticker language («نجد» v3: ink outlines, hard steps, raised tiles, the paper tray), which came from Sukoon. The paintings, the colour meanings and the words stay. The research behind it:
- Apple's guidance: HIG Materials, Color, Buttons, Tab bars, Toolbars, Sheets and Scroll views; *Adopting Liquid Glass*; *Applying Liquid Glass to custom views*.
- WWDC25: *Meet Liquid Glass*, *Get to know the new design system*, *Build a SwiftUI app with the new design*.
- WWDC26: *Communicate your brand identity on iOS*, *Principles of great design*, *What's new in SwiftUI*.
- Codex's survey of apps that did this well: `research/glass-research-codex.md`.

**How strictly to take it.** The owner, 24 Dec 2026: *"you took my glass comment too strictly, ye i want it glassy just too mach the vibe of liquid glass but chill with it you took it like a strict absolute rule."* The feel of Liquid Glass is the aim: soft light, depth, glass controls that answer the finger. It is not a material every surface must be made of. Where a plain soft card reads better (Plus's pages, every screen on the plain page), use the plain soft card. The tables below say what a piece usually is, not what it may never be.

## The sky only under a painting; a plain page everywhere else (owner, 20 Dec 2026)

The sky wash was first behind every screen and sheet (below). Without a painting above it, it read as a bland peach blur ("some of these blur effects look really bad. Especially when there is no illustration"), and a painted band forced onto Settings and the sheets looked "meh". From a side-by-side of the same screens (the wash alone, a painted band, a plain page) the owner chose the plain page: *"yeah looks good with C. Also you dont gotta shove a painting into every screen."*

- **A screen with a painting** carries the painting's own ground down to the page: Home, the family majlis, the welcome, the completion, and Last Ten (its dunes). The owner, 23 Dec 2026, of the wash that stood here before: the gradients *"should extend relative to the illustration down to the background color, no whatever this is right now"*; the sunset Home falling to black was the one he liked. So the fall starts where the painting's foot melts, in the colour the painting stands on (sampled from it, `GroundTone`), ends exactly on the page's colour about half a screen lower, and scrolls with the picture, because it is part of it (`GroundFall` inside `HouseScene`, `MajlisScene` and the others). `.paintedPage()` gives the page and turns the cards to frosted glass.
- **Every other screen and every sheet** stands on one solid page (`PlainPage` / `.plainPage()`: warm paper `plainPage` by day, black (`night`) after Maghrib), with **opaque cards** (white by day, `plainCardNight` at night, a soft shadow by day, no rim). `paperSheet()` resets `skySurface`, so a sheet over a painted screen is plain too. The prayer pause is plain as well: its painting is three cards on the page (`PausePanes`), so the page has nothing to carry on. **The picture is the clock**: it fills with colour as the pause goes by (owner, 23 Dec 2026: "No point of the painting if its sitting there without a purpose"). **Nothing lies over it**: each card's name and the time left stand under it (the time sat on a dark plate that hid the house and the sun, under a veil that looked like a stain; a full-bleed version with the time in the sky was mocked and dropped on 23 Dec 2026, because a number over a painting is what the owner disliked on 8 Dec).
- **A card stands about six points of lightness off its page**, by day and at night, as Revolut's do (measured on the owner's phone, 23 Dec 2026: theirs CCDCDA under E0E8E7; ours were F2EEE7 under F0E9E1, the same colour). By day the page is `E5DCCD`, cards on it are white, and a card on a painted screen is clear glass with a bright rim (below).
- **The light breathes** (`breathes()`): the fall under a painting, and Plus's lilac, reach down and come back over ten seconds, stretched from their top edge so no join moves. Still with Reduce Motion and in Low Power Mode.
- **No painting is added to a screen just to decorate it.** A picture belongs where it means something (the house, the majlis, the trail). The onboarding's reward house is a framed picture on the plain page, as the family's house card is.
- The mushaf follows its own page theme: `plainPage(dark: night)` and opaque verse cards.

## Frosted cards on a painted screen (owner, 16 Dec 2026; narrowed on 20 and 23 Dec, above)

After the first pass the owner asked: *"make everything take the glassy look. Something like Revolut while keeping the core identity."* Revolut floats frosted cards on a rich wallpaper; ours is the painting and the ground falling from it.

- **The fall** (`GroundTone.fall`) is worked out in OKLab, so orange reaches cream or black without a grey or muddy middle. By day it eases in and out; at night it darkens early, as light leaves the ground away from the house. History: until 23 Dec a wash per prayer stood fixed behind the whole screen (`backdrop-*`), in colours of its own; the majlis floor stopped at a line and a paler peach began, drifting to rose.
- **On a painted screen, every content surface is frosted glass** (`FrostedCard` / `.frosted()`; opaque on the plain page): cards, panels, options, fields, verse cards and deed tiles. At night each is a dark standard material with a little milk. By day it is a clear pane: 44% white, no blur, so the hour's colours come through (owner, 24 Dec 2026, of a material under half a coat of white: "way too solid, even on the home screen, give a lil glassy effect"; Home's night cards were the ones he called glassy). Both have a bright rim along their top, a soft glow just inside it (`GlassEdge`), and by day a shadow drawn only outside. Plus's cards are the same ones. Settings and every plain page keep opaque cards: "those cards look fine without like the glassy effect". A tint stains the milk when it means something (the reader's teal, a chosen option's saffron, the lock's state).
- **Controls stay real Liquid Glass**: the tab bar, buttons, header controls and chips.

This keeps Apple's rule in spirit. Content uses *standard materials*, which Apple endorses for the content layer, and only controls use Liquid Glass, so glass controls on a frosted card are never glass on glass.

Small wells inside a card (a neutral icon tile, a quiet day) are see-through (`Palette.well`), not plaster. Progress tracks use opaque `progressTrack` on frost and `progressTrackOnTeal` on teal to keep the remaining length visible. Faint text (`ink3`) is darker by day, because it sits on frosted glass over colour.

## Text and marks on the wash (Codex review r20)

- **On the sky wash or a frosted card, secondary text is softened ink, not grey.** Grey `ink2` sank to 2.2–2.7:1 into the orange wash, so screen subtitles are `ink` at 78%. `ink3` is darker by day. Small text needs 4.5:1, and meaningful marks (a tracker's empty slot, a chevron) need 3:1.
- **Sentences are ink.** Palm means done and red means an error, so an encouraging or next-step line in palm or red reads wrong. Colour stays on badges, ticks and the main action.
- **"Now" wears no ring.** The current verse is its full ink, the ones after it a little dimmed; the prayer of now is its name in full ink and its pages (owner, 17 Dec 2026: the yellow ring with the tick looked bad; 18 Dec: "idk whats with you and the yellow outline on the cards"). `nowRing` is gone.
- **Secondary text straight on the wash is `inkSoft`** (ink at 80% by day). The day wash deepens towards the bottom, where grey `ink2` sank to 2.5:1; `inkSoft` holds 4.5:1 there. Text-only buttons under the main action are full ink. `ink2`/`ink3` stay for text on cards.
- **A glyph on glass over a coloured card takes the card's deep colour** (the reader's teal card: deep-teal glyphs). The glass reads pale there, so cream glyphs failed.
- **A state drawn on content must match the truth**: an app shows its padlock only while the shield holds.
- **A painting at a fixed hour falls from that hour's ground** (the welcome's Asr), like any other.

## The idea: two layers

Apple now builds every screen from two layers. We follow it exactly:

1. **The content layer** is the house in the light of the hour, the majlis, the trail, the cards, the words and the progress. This is where the app's character lives. Apple's brand talk says it in as many words: *"the content layer is the best opportunity to express your brand identity."* Its examples are Gentler Streak (playful illustrations under native navigation) and Moonlitt (an edge-to-edge night sky under small glass controls).
2. **The control layer** is the tab bar, the buttons in a screen's corners and the screen's one main action. These float on **Liquid Glass** over the content, which shows through them and bends in their edges.

**Glass is only for controls.** Apple: *"Don't use Liquid Glass in the content layer."* Cards, the pause clock and the mushaf page are content: they lie on the page (a card face, or a standard frosted material over a painting). **Never glass on glass.**

## The pieces (all in `App/Design`, built from `Glass.swift`)

| Job | Look | Piece |
|---|---|---|
| Moving between the app's places | Apple's tab bar: floating glass, always whole, on a clean page: what scrolls down to it melts away just above (`tabBarScrim`), so no face or verse shows through or under it (it shrank on scroll until 23 Dec; Revolut's stays, and the bright tab should always be in sight). The tab you're on is the **bright** one (ink by day, ivory at night) on the glass pill; the others are grey. No colour (owner, 23 Dec 2026, of Revolut's: "it looks much better when you dont use the primary color for the selected tab instead use brightness"). iOS 26 ignores every request to dim an unselected tab, so each icon and its name are one picture carrying their own brightness | `TabView` in `KhatmatAlBaitApp`, `TabLabel` |
| A screen's one main action | A capsule of **saffron-stained glass**, dark Baloo words. The glass flexes and lights up under the finger. **One per screen.** | `PrimaryButtonStyle` |
| A second action | Glass capsule, ink words: stained sand (`Palette.control`) on the plain page, where clear glass vanished on a white card (owner, 21 Dec 2026: "buttons are a bit hard to see"); clear over a painted screen's sky. With iOS's Increase Contrast the sand is firmer, 3:1 or more, and before iOS 26 the rim is an ink outline | `SecondaryButtonStyle` |
| A choice among a few | Glass capsules (sand on the plain page, clear over a painting's sky); the chosen one stained saffron. Grouped, so the stain slides between them | `ChoiceChipStyle` in a `GlassGroup` |
| Two or three options in settings | Apple's segmented control (its thumb turns to glass as you slide) | `Segments` |
| A switch | Apple's switch, palm when on | `SwitchStyle` |
| Controls in a screen's corner (settings, the streak, back) | Round or capsule **clear glass**, ink glyph, grouped when side by side | `GlassIconButton`, `HeaderTile`, `StreakTile`, `BackTile` |
| A card, a group of rows, a display | **Content**: an opaque card on the plain page (frosted glass with a bright top rim over a painted screen's sky), rounded, **no outline and no step** | `.sticker()`, `GroupCard`, `.panel()`, `.frosted()` |
| A chosen option | Frost stained soft saffron, a bare check at the end (no ring) (the same place on every option, the paywall's plans too) | `OptionCard` |
| A tile you tap in the content (a prayer, a deed) | Its picture under a clear glass rim (bright top-left, fainter bottom-right, a soft sheen inside); it gives a little when pressed. A prayer's sky is faded until prayed, then lights up; a deed's tile fills palm when done. Nothing on its corner | `PrayerStep` + `glassRim`, `DeedTile` |
| A sheet | Apple's sheet with its handle and swipe to close; no ✕. Full height, its face is the plain page. A short sheet (the reader's settings) has the same plain face: over glass its words sat on the blurred verses behind | `paperSheet()` |
| A screen's background | The plain page; under a painting, the painting's own ground falling to that page | `.plainPage()`, `.paintedPage()` + `GroundFall` |
| A note still to do | Dashed, flat | `.dashed()` |

## Rules

- **Tint sparingly.** Colour on glass is for the one main action (saffron) and a choice that's on. Everything else on glass is clear, with ink or cream glyphs. Apple: *"Avoid tinting all your elements. If you want to imbue color into your app, do it in the content layer instead."*
- **The colour meanings stand**: saffron is light, the streak and the main action; palm is done; lilac is Plus. Sky no longer means "back": back is a glass chevron like every system app's.
- **Shapes are concentric.** Controls are capsules or circles. Cards are continuous rounded rectangles (`cardRadius` 24, `heroRadius` 28), and the tiles inside them are rounder by the padding between.
- **Hierarchy comes from layout, not decoration.** No borders, steps or tape to give a thing weight. If a screen needs one to be understood, the layout is wrong.
- **Content runs edge to edge.** The paintings go behind the status bar and under the tab bar; the glass floats over them.
- **Legibility over paintings.** Text on a painting has a soft shadow in the opposite tone. Glass over a busy painting is the regular kind (never clear). Check dawn, noon and night.
- **Motion is the glass's.** Glass controls react to touch on their own (`interactive`). Groups blend and morph (`GlassGroup`). Nothing bounces for decoration.
- **Older iPhones.** On iOS 17 and 18 the same controls sit on a frosted material (`glassSurface` handles it). The deployment target stays iOS 17.
- **Accessibility comes free.** Reduce Transparency frosts the glass, Increase Contrast outlines it, Reduce Motion stills it. Don't fight these with custom fills on glass.

## Doing more with the paintings

- **The ground's light is alive (built, 23 Dec 2026).** The owner, of Revolut's glow: "make the gradients a bit dynamic and reactive". Two soft pools of the hour's own colours lie on the fall under a painting (gold and terracotta at Asr, ember and plum at Maghrib, moonlight at Isha, lamplight in the majlis: `GroundLight.pools`). They slide with the phone's tilt and come to rest however it's held (`TiltFilter`); they lag a little behind a scroll and stretch when the page is pulled; once the painting has scrolled away the fall stays at the top of the screen, paler, so the hour's light never leaves; and they swell warm for two seconds when a prayer is ticked, a page is read or a part of the family's khatmah is done (`GroundGlow.swell`). The cards let it through (`Palette.frost`, 30% milk by day and 36% at night; at 62% and 55% a full tilt changed a card by 1.5 of 255, which no one can see). How much was solved from real screens: every hour, five tilts and the top of the swell, the smallest grey text at 4.6:1 or better. To move it, measure again. The fall itself never moves, and the pools fade before both its ends, so the joins with the painting and the page stay exact. At rest nothing is drawn; off with Reduce Motion and in Low Power Mode.
- **The sky never fades through mud (built, 23 Dec 2026).** Each prayer has its own painting and the app blends neighbours. Orange blended straight into purple is brown, and blue into orange is beige, so two more frames stand between them: `afternoon` (the horizon warms first, under a sky still blue) and `glow` (orange turns through coral to crimson with its richness kept). They're computed from the paintings themselves (`scripts/build_sky_between.py`), for the house and the majlis. The page turns to its night theme when the coral can carry light words, about half an hour before Maghrib (`SkyMoment.dominant`).
- **The house on the Home Screen (built, 23 Dec 2026).** The widgets draw the same `SkyPainting` at the real hour: the words in its sky, a vent lit for each fifth read, the door open once it's done. No sun or moon there, since the words stand in that sky. Medium widgets stand on the plain card with the house as a square picture. The faces live in `Widgets/` and the app shows the same views in Settings, «أدوات الشاشة». After changing the house, run `scripts/build_widget_assets.py`.
- **The house lights up as you read (built).** At Isha the house has five clusters of lit vents, one above each part of the house. At night they light in turn as today's reading goes on, a fifth of the pages each, right to left as Arabic reads. When the reading is done the fifth lights and the door opens. Home and the pause card show the same house. The overlays are built offline by `scripts/build_vents.py` (`vents-dark-1…5`: each cluster unlit, from the dawn painting's own dark vents in the night's colour; subtracting the glow left stains) and drawn by `SkyPainting(lights:)`.
- **Sheets grow out of the control that opens them (built).** The pause from the main button, the record from the streak, Last Ten from its line (`zoomSource` / `zooms`).

- **The sky runs under the glass:** on Home the sky extends behind the status bar and the header's glass, and the tab bar floats over the ground.
- **The trail under glass:** Last Ten's nights glow through the sheet's glass edge as you scroll.
