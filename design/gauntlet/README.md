# Blind gauntlet

Each round, three critics score anonymized App Store sheets of our app and its competitors against one rubric, without knowing which app is ours:
- a senior Gulf-market product designer (Claude Opus)
- a growth and behavioural PM (GPT via Codex)
- a target user, Umm Khalid, a 38-year-old teacher in Riyadh with three children (Claude Sonnet)

Then the apps are unblinded, and the best ideas and worst faults go into the steal and fix lists below.

## Round 1 (7 Dec 2026)

**The letters were A = Opal, B = Khatmah, C = Wagiff, D = Khatmatuna, E = ختمة البيت (ours), F = FivePrayer, G = Siratum, H = Sukoon, I = Ayah.**

| Critic | Ours | Next best |
|---|---|---|
| Designer (/110) | **85** (1st) | Sukoon 81, Siratum 75, Khatmatuna 72 |
| Saudi mother (/110) | **89** (1st) | Sukoon 74, Khatmatuna 73, Siratum 70 |
| PM (/110) | **101** (1st) | Khatmatuna 90, Sukoon 88, Siratum 84 |

On pure visual craft, the designer ranked Opal above us. The mother would install only ours. Her WhatsApp moment is the door opening on the evening of day 12, followed by sharing the house with 14 of its 30 windows lit.

### What all three agreed we got wrong, and what we changed

| Fault | Fix in this round |
|---|---|
| Art boxed into rounded rectangles above the UI (today, house and goal screens) | Full-bleed home scene with the date in its sky and the wird panel standing on its threshold. The house fills the circle screen. Cut-out illustrations sit on the page or break card edges (v2 brief). |
| Stock Liquid Glass tab bar with clipped, unlabelled icons | A matte tray with custom drawn icons and labels, plus a raised mushaf disc. Settings moved into a sheet. Sheets are paper. The tray steps aside while reading. |
| Three finishes at once: painterly art, vector windows and heavy outlines | Painted window sprites (closed or lit) on a painted plaster wall. Dashes are now only for things still to do. |
| The house is hard to read (dark, dotted or lit windows plus colour underlines) | Owner avatar on each window, a legend, a «جزؤك التالي» card, and a per-juz sheet. |
| The house shames when the family doesn't join | Take a juz to help, or release one with no reason asked (`take_juz` / `release_juz`). |
| Plan maths didn't match (20 vs 21; a 29-day month) | Demo and App Store copy now match the planner. When behind, a kind catch-up note gives the new numbers and a "finish a week later" option. |
| Selling the lock (and stats and widgets) before they exist | The paywall lists only real tools, says next to the price what's free forever, and calls the lock "coming soon". A real «سجلّك» record screen was added. |
| Paywall before value | Onboarding's Plus step already leads with "ابدأ مجانًا". Kept. |

### Ideas we took from competitors
- **Khatmatuna:** a per-juz sheet with the range and the owner, juz you can release or take, and dedications (we already had these).
- **Sukoon:** a custom labelled tab bar with the mushaf as its own round action.
- **Siratum:** art with no frame that dissolves into the background, and the forgiving "each day lights something" metaphor (our record screen uses 30 windows).
- **Khatmah:** the exact wird range ("ينتهي عند صفحة …").
- **Opal:** device fade and one panorama across the store panels (next: App Store frames).

### Still open (for round 2)
- App Store frames: one continuous Najdi wall across all six panels, a subscription footnote, and leading with Today, the house and a post-Eid plan.
- Plus is still thin until the lock ships: bigger circles need the Supabase backend live, and widgets need an extension.
- A daily WhatsApp house card, and private daily logs as an option (the PM's privacy point).
- One daily reminder as an alternative to five prayer pings.
