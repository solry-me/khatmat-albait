# Designer critique — nine apps (A–I)

Persona: senior product designer, consumer iOS for Arabic/Gulf audiences. I'm judging the App Store sheets as shipped visual systems. Screen numbers count **left to right on the sheet** ("E, 2nd screen" is the second panel from the left).

---

## 1. Score table

| # | Rubric item | A | B | C | D | E | F | G | H | I |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | First impression | 9 | 3 | 7 | 5 | 9 | 6 | 8 | 8 | 6 |
| 2 | Cultural fit (Saudi/Gulf) | 2 | 6 | 7 | 8 | 9 | 4 | 5 | 9 | 8 |
| 3 | Visual craft & consistency | 10 | 3 | 8 | 7 | 7 | 6 | 8 | 7 | 8 |
| 4 | Illustration ↔ layout integration | 9 | 2 | 4 | 3 | 6 | 4 | 9 | 6 | 7 |
| 5 | Navigation & chrome | 9 | 2 | 6 | 6 | 5 | 5 | 7 | 8 | 8 |
| 6 | Core-loop clarity | 7 | 7 | 7 | 8 | 9 | 7 | 8 | 8 | 5 |
| 7 | Motivation mechanics | 6 | 3 | 6 | 5 | 8 | 4 | 8 | 7 | 2 |
| 8 | Family & social | 3 | 2 | 6 | 8 | 8 | 1 | 2 | 10 | 1 |
| 9 | Trust & pricing fairness | 6 | 6 | 6 | 10 | 8 | 7 | 6 | 5 | 8 |
| 10 | Arabic & RTL quality | 1 | 5 | 8 | 5 | 8 | 5 | 8 | 6 | 9 |
| 11 | Would download / pay | 4 | 4 | 5 | 7 | 8 | 4 | 6 | 7 | 7 |
| | **Total (/110)** | **66** | **43** | **70** | **72** | **85** | **53** | **75** | **81** | **69** |

Short reasons for each score are in §2. On items 3, 4, 5 and 10 the order is **A > G ≈ I ≈ C > E ≈ H > D > F > B**. E leads on the brief overall but **not** on pure craft. A is the most sophisticated visual system in the set, and E has real, fixable craft debt.

---

## 2. Per app

### A: focus / screen-time (English only)
Scores: impression 9 (best "stop scrolling" set here); cultural fit 2 (no Arabic, cold Western sci-fi mood); craft 10; integration 9; chrome 9; loop 7; motivation 6 (a score and gems, leaning gamified); family 3 (leaderboards only); trust 6; Arabic 1; download 4 (wrong market).

**Steal**
- **The device dissolves into the background.** Every phone mockup ends in a **progressive vertical blur plus an opacity fade** into the panel's sky gradient (screens 1–4, 6). The phone never "sits in" a rectangle. It emerges from the atmosphere. This is the main reason the set feels expensive.
- **One continuous gradient field across all six panels,** with **floating rock shards that cross the device silhouette and panel edges** (screens 1, 2, 3, 6). That turns six screenshots into one panorama with depth layers: background haze → device → foreground debris.
- **A hero object as the emotional centre.** The 3D opal on a plinth (screen 3) is the score, the mascot and the brand at once, lit inside a dark cave so it glows. One rendered object carries the identity, so there's no need for illustration everywhere.
- **Headlines built on weight contrast.** "For better **sleep, focus,** and rest." Light and bold weights of one family, with emphasis set by weight rather than colour. Calm and confident.

**Faults**
- No Arabic at all, so nothing to learn about RTL here.
- Screen 5's hero clock sits under a dark boulder, a moodier and more disconnected composition than the rest of the set.
- Social proof ("4.9★ 150K+", award laurels) takes the bottom of two panels. That's fine for this app, but in a religious app that tone reads as boastful.
- The tone is "productivity cult". A Gulf family wird app must be warmer.

**If I were redesigning A:** I'd keep everything visual and change the content. Localise into a real Arabic display face with the same weight-contrast trick, swap the cave and opal for a warm Najdi night sky with one glowing hero object (a lantern or a mushaf on a kursi), and replace "Get back 1h23m" with a gentler promise. As a craft reference it is the bar to hit.

---

### B: khatmah planner (legacy)
Scores: impression 3; cultural fit 6 (correct content, dated feel); craft 3; integration 2; chrome 2 (stock green iOS 6/7 nav bar, "Carrier" status bar); loop 7 (wird card clear); motivation 3; family 2; trust 6; Arabic 5; download 4.

**Steal**
- **The "current wird" card** (2nd screen): from ayah X to ayah Y, start and end page numbers, a big "اقرأ الورد" button, and counts of wirds behind and ahead (الأوراد السابقة ١٢ / القادمة ١٧). It's the clearest "what to read today" pattern in the set.
- **The scanned King Fahd Complex mushaf** (3rd screen). It earns trust immediately.
- **A lock-screen notification that names the exact range** (4th screen).

**Faults**
- Everything is iPhone 5-era: phone frames, "Carrier" status bar, a flat saturated green nav bar, system Arabic font.
- Adhkar grid (5th screen): **rainbow tiles with flat clip-art icons** (sun, moon, man praying), each tile a different colour with no system behind it. A textbook case of pictures pasted into rectangles.
- The yellow "أتممت القراءة" button sits next to the green primary, which clashes and confuses the hierarchy.
- Green English subtitles under every Arabic headline split the attention and look like a template.

**If I were redesigning B:** I'd keep the wird card's information design, which is the best data model here, and rebuild everything around it. One accent colour instead of rainbow tiles, a modern Arabic display face, floating custom chrome, and a calm cream canvas like I's.

---

### C: Muslim habit-quitting companion
Scores: impression 7; cultural fit 7 (Saudi dialect copy: "يوم ورا يوم"، "عشان"; sober palette); craft 8; integration 4 (almost no illustration, just icon tiles and a faint starburst); chrome 6 (near-stock tab bar with outline icons); loop 7; motivation 6 (relapses shown honestly on the chart); family 6 (community feed); trust 6 (a paywall for everything, but a disclosure footnote on every panel); Arabic 8; download 5.

**Steal**
- **A typographic two-tone headline.** Line one in ink, line two in the brick accent ("قبل ما تستسلم / **تذكّر إنك صامل**"). It makes strong Arabic headlines without any art.
- **A strict layout grid for the store panels:** small eyebrow label top-left, wordmark top-right, heavy headline right-aligned, and a one-line footnote at the bottom. All five panels follow it, so it reads as a real system.
- **Dialect microcopy** that sounds like a Saudi friend, not a sheikh or a brochure.
- **A one-line pricing disclosure on every screenshot** ("يتطلب الوصول إلى كامل الميزات اشتراكًا"). Honest, and it builds trust.

**Faults**
- The streak hero (1st screen) is a big "٧١" over a **barely visible beige starburst**. The decoration is too timid to do anything, so the emotional peak has no art.
- The tools grid (2nd screen) is six identical cream tiles with thin line icons, one filled red. Generic dashboard.
- The phone is tilted only on screen 1 and straight on screen 3, which is inconsistent framing.
- The last panel, "إذا ما بديت اليوم متى؟", is a CTA panel with a giant empty area. It reads as unfinished.

**If I were redesigning C:** I'd keep the type, palette and voice, which are the best typographic identity here, and commission one illustration language: e.g. a single warm-light object that "grows" with the streak, set behind the number with a radial vignette rather than a flat starburst.

---

### D: group/personal khatmah (charity)
Scores: impression 5 (plum monotone); cultural fit 8 (dedications "لروح الوالد… رحمه الله" are exactly right); craft 7; integration 3 (a generic open-book icon is the only "art"); chrome 6 (custom circular nav buttons, fine); loop 8; motivation 5; family 8; trust 10 (free, charity, offline); Arabic 5 (Western digits everywhere: 63%, 6/5/19, juz numbers); download 7.

**Steal**
- **The 30-juz grid with three states** (2nd screen): read (dark plum + check), in progress (mid pink), available (pale), plus a summary pill row "٦ متاح / ٥ جاري / ١٩ مقروء". The most legible family-khatmah visualisation in the set.
- **A bottom sheet for each juz** (3rd screen): range "البقرة ٢٥٣ → آل عمران ٩٢", the reader's name, time, and **their du'a quote**. Turns a table into a human moment.
- **The "dedication" field** with ready-made chips (لروح المرحوم، إهداء لأرواح المؤمنين…).
- **Juz, hizb, quarter or page split** in the setup form (6th screen).

**Faults**
- Monochrome plum on plum: the panel background, header, menu rows and grid are all the same hue, so there is no focal point. The home menu (1st screen) is four nearly identical pill rows.
- The header art is a white line-icon book on a plum block, the same treatment as a placeholder.
- **Latin digits inside Arabic UI** (63%, 6, 19, "09:41") for a Saudi audience. Pick Arabic-Indic and commit.
- The detailed table (4th screen) is dense small text with red du'a lines. Hard to scan.

**If I were redesigning D:** I'd keep the grid and du'a sheet. I'd also add a second, warm neutral (cream) so plum becomes an accent rather than a flood, render the 30 juz as a *place* (E's windows idea) rather than squares, and switch to Arabic-Indic numerals.

---

### E: daily wird + family house + seasons (strongest for this brief)
Scores: impression 9 (warm, unmistakably Najdi, distinctive in a sea of green/teal); cultural fit 9 (sadu patterns, Najdi door, dallah, majlis, a faceless figure seen from behind for Laylat al-Qadr, which is respectful); craft 7; integration 6; chrome 5; loop 9; motivation 8; family 8; trust 8; Arabic 8; download 8.

**Steal (what makes it sophisticated)**
- **The completion screen is full-bleed, and the art *is* the layout** (3rd screen). The majlis interior fills the screen, the text "تمّ ورد اليوم / تقبّل الله" sits on a **dark vignette that fades the painting into the floor colour**, and the CTA sits in the vignette. The best art/layout integration in the Arabic apps.
- **Laylat al-Qadr screen** (4th screen): the painted top **fades into the navy UI colour**, so the illustration and the card surface share one colour field. The big "ليلة ٢١" title is **overlaid on the art itself**, and an eight-pointed-star progress row continues the motif into the UI. Sophisticated.
- **Prayer strip as five tiny sky tiles** (1st screen): **the same mud-brick skyline on every tile, with only the sky's time of day changing** (dawn pink → noon blue → asr gold → maghrib red → isha navy). A small idea, art-directed as a system: each tile is an icon, a progress state and a time cue at once.
- **The family "house"** (2nd screen): crenellated Najdi parapet with juz "windows" that light up. A metaphor that turns 30 numbers into a place.
- **A red-on-cream sawtooth (sadu) border** across the top of every store panel ties the set together.

**Faults**
- **Art slammed into rectangles on three key screens.** Today's door (1st screen) is a painting cropped into a rounded rectangle with a hard edge onto the cream card. The house (2nd screen) is a framed picture with UI drawn on top. The goal screen hero (6th screen) is a stock-feeling rounded-rect banner (dallah + mushaf on kursi) floating above a form. On these screens the art is *decoration above* the UI, not *the* UI.
- **Vector-on-paint seam in the house.** The juz windows are flat vector arch shapes with **dashed outlines** placed over a painterly wall, two rendering styles in one object. The coloured underlines under each window (member colours?) have no visible legend.
- **Dashed borders overused.** Card outlines, buttons, checklist chips and goal options are all dashed. On iOS, dashed reads as "empty slot / placeholder / drop target", so the selected goal looks less real than it should. Save dashes for "not yet assigned".
- **Chrome is the weakest layer.** The tab bar (zoomed, 1st/2nd/5th screens) is a glass pill with **stock filled glyphs (gear, house, book, sunrise)**, and its **labels are clipped by the device edge**. The glass blurs avatars through it, which clashes with the flat heavy-outline cards above. Home vs "today" (house vs sunrise) is ambiguous.
- Mixed rendering styles across the set: painterly oil (door, majlis), flat vector (windows, icons) and heavy 2px black "neo-brutal" outlines on device and cards. Each is fine, but three at once reads assembled rather than designed.

**If I were redesigning E:** Make every hero *bleed*. Today's door should run to the screen top behind the date header, with a vignette fading into the cream card so the progress number sits *on* the threshold. The family house should be the full screen top, with windows painted into the wall in the same brush style (lit with warm glow, not vector outlines), and member colour shown as a small avatar beside the lit window. Replace the stock tab glyphs with a custom four-icon set drawn in the same heavy stroke as the cards (door, mushaf, house, sun-over-wall), put labels inside the pill, and drop the glass blur for a solid cream bar with a top hairline. Cut dashes back to unassigned juz only. Pick **one** finish (painterly + soft UI, or flat + outline) and push the other out.

---

### F: prayer habit / overlay reminders
Scores: impression 6; cultural fit 4 (Indonesia-flavoured: Jakarta/Surabaya, Latin wordmark); craft 6; integration 4; chrome 5; loop 7; motivation 4 (a 3D flame and "١٧١ صلوات متتالية" push grind and guilt); family 1; trust 7 (a free-premium option); Arabic 5 (Western digits in the hero numbers, "11:40 AM", N/E/S/W); download 4.

**Steal**
- **Highlighter-block keywords:** one word per headline sits on a solid teal block ("سلسلة **صلاتك**"). Bold, readable at thumbnail size, and it works fine in RTL.
- **Sticker overshoot:** the qibla compass (4th screen) is drawn **larger than the phone with a white die-cut outline**, breaking out of the device. Good energy for one hero panel.
- **"ما الذي يؤخّر صلاتك؟" radar chart** (6th screen): reflective stats about *why*, not just *how many*.

**Faults**
- The **tree on the completion sheet (3rd screen) is pasted in.** It's cropped by the sheet's right edge, with a grey scribble shadow that doesn't match the flat UI. Pure "picture in a rectangle".
- A huge 3D gradient flame with "78" (2nd screen): borrowed gamification iconography with no Islamic or Gulf meaning, and fire imagery is a questionable choice next to prayer.
- Charts float as separate cards over a tilted phone (5th/6th screens), cluttered and cropping each other.
- Latin brand and city names inside an Arabic UI.

**If I were redesigning F:** I'd drop fire for a calmer accumulating metaphor, make the tree the *background* of the today screen (anchored to the bottom edge, fading into the sky colour) instead of a sticker on a sheet, and localise numerals and cities.

---

### G: prayer times + paid app lock + garden
Scores: impression 8; cultural fit 5 (voxel and Minecraft-like toy worlds, which is global and childish rather than Gulf); craft 8; integration 9; chrome 7; loop 8; motivation 8 (planting, excused days); family 2; trust 6 (lock is paid, extra adhan voices paid); Arabic 8 (Arabic-Indic numerals consistently, good headline face); download 6.

**Steal**
- **Art with no container.** The floating island (1st screen) and the monthly garden (3rd screen) **sit directly on the peach background and dissolve into soft cloud/mist at their base**, so the art has no frame at all. The garden plate even **bleeds off the right panel edge**, which says "this world continues". The best integration technique among the religious apps.
- **Isometric grid = calendar.** Each tile is a day number, and each tree's state (green, autumn, sapling) encodes how the day went. Data visualisation disguised as a world.
- **Year-in-gardens summary** (5th screen): 12 plots in a small-multiples grid. A shareable "annual wrap".
- **Drag a coloured "prayer drop" into the garden** to log (2nd screen): tactile and specific. The three orbs (في وقتها / قضاء / فائتة) work as a status legend.

**Faults**
- The voxel aesthetic is off-brand for a Gulf family wird app and reads as a children's game.
- The widgets panel (4th screen) is cropped at the top with the headline in the middle. The composition looks accidental.
- The 2nd screen's big white card on peach looks like a raw modal screenshot, with a flat card and a tiny island lost in white space.
- The year view repeats 12 identical-looking plots, so variation is too small to read.

**If I were redesigning G:** I'd keep the unframed, mist-dissolving composition and the tile-as-day mechanic, and re-skin it from voxels to a hand-painted Najdi oasis (palms, a falaj channel), so the same mechanic feels regional and adult.

---

### H: family prayer-time app lock
Scores: impression 8; cultural fit 9 (بابا in shemagh, ماما in hijab, kids; warm earthy palette); craft 7; integration 6; chrome 8 (fully custom tab bar); loop 8; motivation 7 (a 90-day trail, notes); family 10; trust 5 (parental control on a subscription, child-surveillance tone); Arabic 6 (Western digits: "4:36 ص", "2/5", "90 - 8"); download 7.

**Steal**
- **Floating family "status callouts"** that **break the device frame** ("لولو ✓ صلّت الظهر", "بابا 🔒 أقفل ساعة هادئة"). Each is a cream card with a heavy outline and an avatar that overlaps the card edge. It makes the family feel *present* at a glance and adds depth over the phone.
- **Layered composition with an offset colour slab** (every panel): the phone sits on a rotated colour slab (teal, yellow, blue, red), held with a **washi-tape strip** at the top. A scrapbook feel, warm and domestic, and consistent across all six panels.
- **The prayer timeline as a trail** with five check-dots and the current prayer as a gold medallion (3rd screen), plus a **custom tab bar**: labelled pill tabs with a yellow selected pill and the mushaf as a separate round button. The best chrome among the Arabic apps.
- **Eyebrow + two-line headline + subline** on every panel. A strong, disciplined type rhythm.

**Faults**
- **Three illustration styles collide.** Pixar-ish 3D-cartoon avatars, a painterly landscape trail (3rd/4th screens) and flat UI icons. The trail painting is a rectangle clipped into a card with a header bar slapped over it.
- **Western numerals and mixed scripts** ("4:36 ص", "2 / 5", "90 - 8") look unpolished in an otherwise Arabic-first set.
- Screens are busy: callouts cover key UI (on screen 2, یوسف's callout hides the day timeline) and the actual product is hard to read.
- Parental-control language ("أقفل"، "العابها تنتظر العصر") leans toward control. It needs warmer framing.

**If I were redesigning H:** I'd unify on one avatar style (flat or painterly, matching the trail art), let the trail painting fill the home screen behind the timeline with a gradient fade into the card colour, switch to Arabic-Indic numerals, and reduce the callouts to two per panel so the product shows.

---

### I: premium mushaf reader
Scores: impression 6 (beautiful but expected); cultural fit 8; craft 8; integration 7 (the ornament is native: surah cartouches and page-number medallions are part of the page); chrome 8 (floating glass capsules, a modern iOS idiom); loop 5 (a reader with no daily-goal story); motivation 2; family 1; trust 8 ("بدون إعلانات"); Arabic 9 (best Quran typesetting); download 7.

**Steal**
- **Floating capsule controls over the page** (4th/5th screens): reciter, auto-scroll, search and settings float as translucent pills, so the mushaf runs edge to edge under them. The chrome serves the text.
- **Page "thumb rail"** (4th screen): a vertical strip of tiny page glyphs with the current page in a dark medallion. Elegant navigation.
- **Generous line spacing in large Uthmani text** (3rd screen) for elders: a "large-text mode" that still looks like a mushaf.
- **Tafsir with highlighted quoted words** in red (5th screen).

**Faults**
- The store set mixes framed phones (1–3) with frameless full-bleed crops (4–5) and a rotated landscape spread (6). Three framing systems.
- The headlines are plain bold black on beige with no brand colour, no eyebrow and no hierarchy. A weak first impression for a premium product.
- Nothing about habits, daily goals or family, so for this brief it's a component, not an app.

**If I were redesigning I:** I'd keep the reading surface and floating chrome untouched and add a thin "today's wird" band: a progress hairline at the top of the page that fills as you reach the day's last ayah, and an end-of-wird page ornament instead of a modal.

---

## 3. Overall ranking (for this brief)

1. **E (85).** The only app whose concept, culture and seasons match the brief. Its full-bleed moments (completion, Laylat al-Qadr) are the best in the set, but three hero screens box their art and the chrome is stock.
2. **H (81).** The most convincing *family* product and the best Arabic-app chrome. Undermined by clashing illustration styles and Western digits.
3. **G (75).** The strongest art/layout integration of the religious apps (unframed, mist-dissolving worlds). The voxel aesthetic is the wrong culture.
4. **D (72).** Best family-khatmah data model and fully trustworthy (charity). Visually monotone, no art, Western digits.
5. **C (70).** The best purely typographic identity and voice. Illustration is nearly absent.
6. **I (69).** The best Quran reading surface and chrome. No habit loop.
7. **A (66).** The most sophisticated visual system overall, the craft benchmark, but no Arabic and the wrong tone and market.
8. **F (53).** Bold headlines and sticker energy, but pasted-in art, fire-streak grind and weak localisation.
9. **B (43).** A good wird data model inside an iOS-6-era skin.

---

## 4. Steal list (ranked)

1. **Art bleeds and vignettes into the UI colour instead of sitting in a frame.** (E 3rd/4th screens; G 1st/3rd screens; A device fade.) Make it the house rule for every hero.
2. **Juz "windows" that light up in a family house.** (E 2nd screen.) Combined with D's three-state legend (مقروء / جاري / متاح) and per-juz du'a sheet.
3. **Prayer strip as five sky tiles: same skyline, only the time of day changes.** (E 1st screen.)
4. **Family status callouts with avatars that break the device frame,** on store panels and as in-app toasts ("بابا ✓ قرأ ورده"). (H.)
5. **A custom labelled pill tab bar with the mushaf as a separate round action.** (H.)
6. **Device dissolve and one continuous gradient across store panels, with foreground objects crossing panel edges.** (A.)
7. **Unframed isometric world as calendar, plus a year-in-plots annual summary.** (G.) Re-skinned as a Najdi oasis or a growing house.
8. **The wird card: exact ayah/page range, a big read button, counts behind and ahead.** (B 2nd screen.)
9. **Two-tone Arabic headline + eyebrow + footnote grid, Saudi-dialect microcopy, and an on-screenshot subscription disclosure.** (C.)
10. **Floating capsule controls over a full-bleed mushaf, plus a page thumb rail.** (I.)

## 5. Fix list (ranked)

1. **Illustrations boxed into rounded rectangles above the UI.** (E today/house/goal screens, F tree, H trail, B tiles.) Compose the art *with* the layout: bleed it to the top edge, fade it into the surface colour, and overlay the key number or text on it.
2. **Stock or default chrome** (E's stock tab glyphs with clipped labels and glass blur clashing with flat outlined cards; B's green nav bar; C's near-stock tab bar). Draw a custom icon set in the app's own stroke.
3. **Western digits and mixed scripts in Arabic UIs.** (D, F, H, A.) Use Arabic-Indic numerals throughout, including times and percentages.
4. **Mixing illustration styles.** (H 3D avatars + painterly + flat; E painterly + vector windows + neo-brutal outlines.) Pick one finish.
5. **Guilt and grind streak iconography** (F's 3D flame "171 consecutive", A's score). Use accumulating, forgiving metaphors (G's garden, E's lit windows) and pause days.
6. **Monochrome floods with no focal point.** (D's plum on plum.) Use a neutral canvas plus one accent.
7. **Dashed borders as decoration.** (E.) Dashes mean "empty / unassigned"; reserve them for that.
8. **Inconsistent store framing:** tilted vs straight phones, framed vs full-bleed crops, landscape spreads, and a cropped widget panel. (C, I, G 4th screen.)
9. **Busy store panels whose overlays hide the product.** (H screen 2, F screens 5–6.)
10. **Childish or foreign-culture worlds** (G voxels, F Indonesia, A sci-fi) for an adult Gulf family audience. Keep the mechanic and re-skin it regionally.

## 6. Blue ocean

1. **A painted world that *is* the interface.** No app here fully commits: E gets there on two screens, G does it in voxels. A Najdi house or oasis rendered as the home screen, with UI elements painted *into* it (lit windows, lanterns, open doors) in one brush style, would be unmatched.
2. **Arabic typographic craft at A's level.** A real display/text pairing, weight-contrast headlines, Arabic-Indic numerals, tuned line height for mixed Quranic and UI text. Nobody combines A's polish with Arabic.
3. **Seasonal art direction.** Palette, lighting and illustration that shift by themselves for Ramadan nights, the last ten, Eid and Shawwal (E hints at it with its navy Laylat al-Qadr). A calendar-driven visual identity.
4. **Warm family presence without surveillance.** H proves family is compelling but frames it as control. Gentle ambient presence ("the house lit 3 windows tonight") plus du'a exchanges (D) instead of locks and reports.
5. **A store panel set as one panorama.** A's continuous-world technique applied to a Gulf scene (one wall or skyline running across all six panels) would stop the scroll in Saudi search results, where every competitor is a green/teal grid.
