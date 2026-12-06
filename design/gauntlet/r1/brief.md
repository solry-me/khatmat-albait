# Blind critique brief

You are one of three independent critics reviewing **nine anonymized iPhone apps, labelled A–I**. This is a blind review: judge only what is in this folder.
- Don't search the filesystem outside `/tmp/gauntlet/r1/`.
- Don't look apps up online.
- Don't guess which real brands they are.

## Materials
- `sheets/A.jpg` … `sheets/I.jpg`: each app's App Store screenshots in one image. Open and look at **every** sheet carefully, zooming in where the text is small. When you need more detail, crop or enlarge parts with Python/PIL into `/tmp/gauntlet/r1/work-<your-role>/`.
- `features.md`: a neutral feature summary for each app.

## Context
Someone wants to build the best Arabic-first daily Quran-wird habit app for Saudi and Gulf families. It would have:
- a reading plan
- prayer-linked reading
- family sharing of the 30 juz
- Ramadan, last-10-nights and post-Ramadan seasons
- later, an app lock until the wird is done
- free worship content with paid tools

The goal is to **take the best ideas from every app and fix their faults**, in both **functionality** and **design**.

## Rubric
Score every app from 1 to 10 on each item and justify each score briefly.
1. **First impression:** the 3-second glance. Would I stop scrolling?
2. **Cultural fit** for Saudi and Gulf families: imagery, tone and religious sensitivity.
3. **Visual craft and consistency:** type, colour, spacing, components, and whether it feels like one coherent system.
4. **Illustration and layout integration:** do the illustrations, imagery or ornaments complement the layout around them, or do they look like pictures pasted into rectangles?
5. **Navigation and chrome:** do the tab bar, sheets and system controls fit the app's own visual language, or do default iOS chrome and style clashes show?
6. **Core-loop clarity:** is it obvious what to do today and how much is left?
7. **Motivation mechanics:** streaks, celebration and progress. Are they healthy and encouraging, or guilt and grind?
8. **Family and social:** does it make doing it together feel real and pleasant?
9. **Trust and pricing fairness:** for a religious-context app.
10. **Arabic and RTL quality:** typography, direction, mixed numerals, line spacing and alignment.
11. **Would download / would pay**, from your persona's point of view.

## Output
Write your report to the file named in your task, in Markdown, with these sections:
1. **Score table:** apps A–I by rubric items 1–11, plus a total.
2. **Per app:** the 2–4 best ideas worth stealing and the 2–4 concrete faults. Be specific, pointing to the screenshot (e.g. "C, 3rd screen: …").
3. **Overall ranking** with one line of reasoning each.
4. **The steal list:** the 10 most valuable ideas from across all apps, ranked, each saying which app it comes from.
5. **The fix list:** the 10 most important faults to avoid or improve on, ranked.
6. **Blue ocean:** 3–5 things none of these apps do well that a new app could win on.
7. For **each app separately, especially the strongest**, give a short "if I were redesigning this" paragraph.

Be honest and harsh where it's earned; flattery is useless. Don't hold back on any app.
