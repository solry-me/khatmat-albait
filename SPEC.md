# ختمة البيت: product spec

**One line:** a family finishes the Quran together, and each of them reads a little every day.

The app lock (your distracting apps stay locked until the day's reading is done) is built and joins in an update once Apple allows it: LOCK.md. How things look is in `design/`.

- **Who it's for:** Arabic-speaking Muslims with iPhones. Marketing goes to the Gulf first, but the app is released in every country.
- **What it is:** a daily reading and prayer habit app that people use all year. Ramadan is the launch campaign and a special mode inside the app, not the whole product.
- **Launch:** live on the App Store by **20 January 2027**. Ramadan starts **8 February 2027**, and Eid is around 9 March.

The owner proofreads all Arabic text and has all religious text checked.

---

## 1. Rules that don't change

1. **Never change Quran text.** Use Tanzil's text exactly as it is. AI never writes, edits or "fixes" any Quran text, adhkar or du'a.
2. **Every du'a and dhikr shows its source**, for example "رواه الترمذي" or the Hisn al-Muslim number. Copy it word for word from the source.
3. **No religious rulings (fatwa) in the app.** Features stay neutral. Example: "pause days" exists, but the app never says who should use it or why.
4. **Worship is free. Tools are paid.** The Quran, adhkar, du'a, reminders and the Ramadan and last-10-nights content are free for everyone. Plus pays for tools: when you will finish, your week's rhythm, the year month by month, more and bigger houses and, with the lock, locking more apps. This answers the most common 1-star complaint in this category: "why charge for a religious app?"
5. **The lock should never feel like a trap.** Emergency unlock always works (limited per day). Phone calls are never blocked. Chat apps are off the lock list by default. FivePrayer's Saudi reviews include "Locked all my apps and won't open".
6. **Anyone who can't afford Plus can get it free.** This is a "can't afford it?" option. FivePrayer's reviewers love it.

---

## 2. What it does

### Built (no Apple Developer account needed)

| # | Feature | Notes |
|---|---|---|
| A1 | **Quran reader** | Tanzil Uthmani text plus Tanzil's quran-data for the 604 Madinah mushaf page boundaries. Show it page by page, right to left. Use the **Amiri Quran** font (OFL licence, made for Tanzil's text), and check how it renders on real pages. Credit Tanzil and link to tanzil.net on the About screen. |
| A2 | **Reading plan** | A daily goal is set prayer by prayer, none included; a khatmah's day is worked out from its finish (one in Ramadan ≈ 20 pages a day). The plan recalculates if the user falls behind and never tells them off. |
| A3 | **Reading progress** | A verse is marked by swiping its card. In page layout, pulling the next page up (or pressing its edge) marks the page. It runs on trust, with no attempt to catch cheating. |
| A4 | **Prayer times and tracker** | Use **adhan-swift** (MIT licence) to calculate times. Pick the method automatically by country, for example Umm al-Qura for Saudi Arabia. Track the 5 prayers. Local notifications for each prayer. |
| A5 | **Streak** | One streak: days the reading was completed. Keep it simple. |
| A6 | **Hijri awareness** | Use `Calendar(identifier: .islamicUmmAlQura)`. Ramadan mode turns on automatically on 1 Ramadan, last-10-nights mode from the 21st night, and Shawwal mode after Eid. Let the user shift the date by ±1 day, since countries can start a day apart, and say whether this Ramadan has 29 or 30 days. The day starts after Fajr, or at midnight if the user prefers. |
| A7 | **Houses** (family and friends) | Backend: Supabase free tier with anonymous sign-in and a display name. A house shows each member's progress for today. Shared khatmah: the 30 juz are split among members, and each person ticks off theirs. Invite with a short code plus a link you share on WhatsApp (custom URL scheme for now). Free: 1 house of up to 10 people. Plus: 10 houses of up to 30. |
| A8 | **Onboarding** | Nine short steps, ten with the lock. It never forces payment. |
| A9 | **Paywall** | Plain StoreKit 2, with a local StoreKit configuration file so purchases can be tested without an account. **Yearly SAR 99** with 7 days free (the finish date needs three days of reading before it can be told, so a shorter trial would end as it appears); **monthly SAR 29**, no trial. Only the Saudi price is set by hand. The paywall must show the price, the billing period, the auto-renew terms, and links to the terms and privacy policy, plus a Restore button. Apple checks all of these. |
| A10 | **Can't afford Plus** | One sentence and one button. It turns Plus on, on this phone. No proof required. |
| A11 | **Analytics** | No SDK. The events in section 5 are written only by debug builds; what is measured comes from App Store Connect and counts in the database. |

### After joining Apple Developer (do this the day the account is approved)
1. **Request Family Controls (Distribution) for the main app and every extension at the same time.** Waits run from 1 day to over a month. You can build and test on your own phone with the development entitlement straight away, but TestFlight and the App Store need the distribution approval.
2. **The lock itself:**
   - `FamilyActivityPicker`: the user chooses apps and categories (3 free, no limit with Plus).
   - `ManagedSettings`: shields the chosen apps until today's reading is done, then removes the shields.
   - `DeviceActivity`: resets each day at a time the user picks. The default is after Fajr.
   - **ShieldConfiguration extension:** custom lock screen showing today's pages left and a progress bar.
   - **ShieldAction extension:** iOS doesn't let the lock screen open your app directly, so tapping the button sends a notification that opens the reader. Check this behaviour on a real device.
   - **Emergency unlock:** «فتح مؤقت لـ ٥ دقائق», 2 times a day. The count goes up by 1 with Plus.
3. **Sign in with Apple** (optional), to keep house membership across phones.
4. **Associated domains / universal links** for nicer invite links, if there's time. Not required for launch. What they need: INVITES.md.

**15 January decision:** if the distribution entitlement hasn't arrived, ship without the lock (the reader, plan, prayers, houses and streak work on their own) and add it in an update (LOCK.md says how to switch it on).

---

## 3. Screens and words

The app's words are in `App/Copy/Copy.swift`. Write in plain, warm Arabic that every Arab understands, and keep dialect for marketing. The app says «قراءة اليوم», never «وِرد», and has no dots between words (`scripts/check_refs.py` fails on either).

---

## 4. Not in v1 (on purpose)
- Android (the app lock is iPhone-only anyway)
- English and Quran translations (Tanzil's translations are non-commercial only, so they need separate licences)
- Audio recitation and tafsir
- Any AI feature
- Accounts or email login
- Ads

---

## 5. What to measure

Analytics events: `onboarding_done`, `goal_set`, `lock_enabled`, `paywall_shown`, `trial_started`, `purchase`, `cant_afford_used`, `wird_completed`, `circle_created`, `invite_shared`, `circle_joined`, `emergency_unlock`.

| Measure | Target (rough) |
|---|---|
| Install → onboarding done | > 60% |
| Paywall seen → trial or purchase | > 3% |
| Day 1's reading completed | > 40% of installs |
| Invites sent per house creator | > 2 |
| Still completing the reading on day 7 | > 25% |

**Stop rule:** by Ramadan day 10, if fewer than about 1% of first downloads start a trial **and** houses aren't growing by themselves (the store's version records no visits to the page about Plus, so those can't be counted), stop putting time into growth, write down what you learned, and move to STEP.

---

## 6. App Store listing

«ختمة البيت» on its own: «ورد» clashes with flower shops and Microsoft Word in search. The listing's texts and pictures are kept privately until it is submitted.

---

## 7. Dates

These hold only once the Apple Developer account is approved, which can take weeks.

| Dates | Work |
|---|---|
| 1–10 Jan | TestFlight with 15–20 testers: family, the local Arabic community, Arab users on X and Discord |
| 10–15 Jan | Fix bugs, submit to Apple. **15 Jan: lock in or out.** |
| 15–20 Jan | Approved and live |
| 5 Jan–7 Feb | Creator outreach. Posts go out 5–10 Feb: in 2025 and 2026 Saudi searches for «ختمة» were near zero until the day before Ramadan, then rose for three days. |
| 8 Feb–9 Mar | Ramadan: watch the numbers in section 5 every day |
