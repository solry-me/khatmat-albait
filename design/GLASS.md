# Liquid Glass: how the app looks from Dec 2026

Hamza, 16 Dec 2026: "I think the app will look better using Apple's Liquid Glass design philosophy. I wanna move away from how Sukoon does it, I feel like we're just copying them too much. The illustrations can stay the same; I even think we can do some cool stuff with them."

This file replaces the sticker language («نجد» v3: ink outlines, hard steps, raised tiles, the paper tray), which came from Sukoon. The paintings, the colour meanings and the words stay. The research behind it:
- Apple's guidance: HIG Materials, Color, Buttons, Tab bars, Toolbars, Sheets and Scroll views; *Adopting Liquid Glass*; *Applying Liquid Glass to custom views*.
- WWDC25: *Meet Liquid Glass*, *Get to know the new design system*, *Build a SwiftUI app with the new design*.
- WWDC26: *Communicate your brand identity on iOS*, *Principles of great design*, *What's new in SwiftUI*.
- Codex's survey of apps that did this well: `research/glass-research-codex.md`.

## The idea: two layers

Apple now builds every screen from two layers. We follow it exactly:

1. **The content layer** is the house in the light of the hour, the courtyard, the trail, the cards, the words and the progress. This is where the app's character lives. Apple's brand talk says it in as many words: *"the content layer is the best opportunity to express your brand identity."* Its examples are Gentler Streak (playful illustrations under native navigation) and Moonlitt (an edge-to-edge night sky under small glass controls).
2. **The control layer** is the tab bar, the buttons in a screen's corners and the screen's one main action. These float on **Liquid Glass** over the content, which shows through them and bends in their edges.

**Glass is only for controls.** Apple: *"Don't use Liquid Glass in the content layer."* Cards, the pause clock and the mushaf page are content: they lie on the page (a card face, or a standard frosted material over a painting). **Never glass on glass.**

## The pieces (all in `App/Design`, built from `Glass.swift`)

| Job | Look | Piece |
|---|---|---|
| Moving between the app's places | Apple's tab bar: floating glass, shrinks while a long page scrolls, the selected tab in `tabTint` (deep amber; lamplight at night) | `TabView` in `BaadWirdakApp` |
| A screen's one main action | A capsule of **saffron-stained glass**, dark Baloo words. The glass flexes and lights up under the finger. **One per screen.** | `PrimaryButtonStyle` |
| A second action | Clear glass capsule, ink words | `SecondaryButtonStyle` |
| A choice among a few | Clear glass capsules; the chosen one stained saffron. Grouped, so the stain slides between them | `ChoiceChipStyle` in a `GlassGroup` |
| Two or three options in settings | Apple's segmented control (its thumb turns to glass as you slide) | `Segments` |
| A switch | Apple's switch, palm when on | `SwitchStyle` |
| Controls in a screen's corner (settings, the streak, back) | Round or capsule **clear glass**, ink glyph, grouped when side by side | `GlassIconButton`, `HeaderTile`, `StreakTile`, `BackTile` |
| A card, a group of rows, a display | **Content**: the card face, rounded, **no outline and no step**. A soft warm shadow by day; at night the lighter face is enough | `.sticker()`, `GroupCard`, `.panel()` |
| A chosen option | Soft saffron face with a saffron ring | `OptionCard` |
| A tile you tap in the content (a prayer, a deed) | Its picture, no outline; it gives a little when pressed. Now: the saffron ring. Done: the palm tick on its corner | `PrayerStep`, `DeedTile` |
| A label on a painting (the pause clock) | A dark **frosted material** plate (a standard material, not glass: it's content) | `PrayerPause` |
| A sheet | Apple's sheet with its handle and swipe to close; no ✕. Full height, so its face is the app's page. On iOS 26 its corners are the system's | `paperSheet()` |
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

## Doing more with the paintings (next)

- **One sky in motion:** tapping a prayer zooms into its pause screen in the same light (a zoom transition from the tile), so "one picture everywhere" becomes one continuous picture.
- **The sky runs under the glass:** on Home the sky extends behind the status bar and the header's glass, and the tab bar floats over the ground.
- **The trail under glass:** Last Ten's nights glow through the sheet's glass edge as you scroll.
