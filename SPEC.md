# ختمة البيت: product spec v1

> This spec began as a lock-first idea under a working name. The app is now «ختمة البيت»: the family khatmah and the daily wird lead, and the lock is a later add-on (LOCK.md). Later decisions live in the code and design/.

**One line:** your distracting apps stay locked each day until you've read your Quran portion (wird).
Arabic tagline (lock build): **«القرآن أولًا، ثم جوالك»**

- **Who it's for:** Arabic-speaking Muslims with iPhones. Marketing goes to the Gulf first, but the app is released in every country.
- **What it is:** a daily wird and prayer habit app that people use all year. Ramadan is the launch campaign and a special mode inside the app, not the whole product.
- **Launch:** live on the App Store by **20 January 2027**. Ramadan starts **8 February 2027**, and Eid is around 9 March.

Written 6 December 2026. The owner proofreads all Arabic text and has all religious text checked.

---

## 1. Rules that don't change

1. **Never change Quran text.** Use Tanzil's text exactly as it is. AI never writes, edits or "fixes" any Quran text, adhkar or du'a.
2. **Every du'a and dhikr shows its source**, for example "رواه الترمذي" or the Hisn al-Muslim number. Copy it word for word from the source.
3. **No religious rulings (fatwa) in the app.** Features stay neutral. Example: "pause days" exists, but the app never says who should use it or why.
4. **Worship is free. Tools are paid.** The Quran, adhkar, du'a, reminders and the Ramadan and last-10-nights content are free for everyone. Premium pays for tools: locking more apps, bigger circles, statistics, widgets and custom schedules. This answers the most common 1-star complaint in this category: "why charge for a religious app?"
5. **The lock should never feel like a trap.** Emergency unlock always works (limited per day). Phone calls are never blocked. Chat apps are off the lock list by default. FivePrayer's Saudi reviews include "Locked all my apps and won't open".
6. **Anyone who can't afford Premium can get it free.** This is a "can't afford it?" option. FivePrayer's reviewers love it.

---

## 2. Build order

### Phase A: no Apple Developer account needed (start now)
Everything here runs on your own iPhone using Xcode's free account.

| # | Feature | Notes |
|---|---|---|
| A1 | **Quran reader** | Tanzil Uthmani text plus Tanzil's quran-data for the 604 Madinah mushaf page boundaries. Show it page by page, right to left. Use the **Amiri Quran** font (OFL licence, made for Tanzil's text), and check how it renders on real pages. Credit Tanzil and link to tanzil.net on the About screen. |
| A2 | **Wird plan** | Goal → pages per day, calculated from the days left. One khatmah in Ramadan ≈ 20 pages a day. Offer a "4 pages after each prayer" split (a well-known Ramadan method). The plan recalculates if the user falls behind and never tells them off. |
| A3 | **Reading progress** | Pages are marked as read when the user taps «قرأتُ هذه الصفحة» or swipes past a page after a few seconds. It runs on trust, with no attempt to catch cheating. |
| A4 | **Prayer times and tracker** | Use **adhan-swift** (MIT licence) to calculate times. Pick the method automatically by country, for example Umm al-Qura for Saudi Arabia. Track the 5 prayers, plus taraweeh and qiyam in Ramadan. Local notifications for each prayer. |
| A5 | **Streak** | One streak: days the wird was completed. Keep it simple. |
| A6 | **Hijri awareness** | Use `Calendar(identifier: .islamicUmmAlQura)`. Ramadan mode turns on automatically on 1 Ramadan, last-10-nights mode from the 21st night, and Shawwal mode after Eid. Let the user shift the date by ±1 day, since countries can start a day apart. |
| A7 | **Circles** (family and friends) | Backend: Supabase free tier with anonymous sign-in and a display name. A circle shows each member's wird progress for today. Shared khatmah: the 30 juz are split among members, and each person ticks off theirs. Invite with a short code plus a link you share on WhatsApp (custom URL scheme for now). Free: 1 circle, up to 10 people (owner, 20 Dec 2026; was 5). Premium: several circles, up to 30 people each. |
| A8 | **Onboarding** | Screen list in section 3. |
| A9 | **Paywall** | StoreKit 2 with a local StoreKit configuration file, so you can test purchases without an account. Use RevenueCat (free at your size) for offerings and price tests. The paywall must show the price, the billing period, the auto-renew terms, and links to the terms and privacy policy, plus a Restore button. Apple checks all of these. |
| A10 | **Can't afford Premium** | A short form with one sentence and one button. It sets a server-side flag that unlocks Premium. No proof required. |
| A11 | **Analytics** | Use a free tier such as TelemetryDeck or PostHog. Events are listed in section 5. |

### Phase B: after joining Apple Developer (do this the day the account is approved)
1. **Request Family Controls (Distribution) for the main app and every extension at the same time.** Waits run from 1 day to over a month. You can build and test on your own phone with the development entitlement straight away, but TestFlight and the App Store need the distribution approval.
2. **The lock itself:**
   - `FamilyActivityPicker`: the user chooses apps and categories.
   - `ManagedSettings`: shields the chosen apps until today's wird is done, then removes the shields.
   - `DeviceActivity`: resets each day at a time the user picks. The default is after Fajr.
   - **ShieldConfiguration extension:** custom lock screen showing today's pages left and a progress bar.
   - **ShieldAction extension:** iOS doesn't let the lock screen open your app directly, so tapping the button sends a notification that opens the reader. Check this behaviour on a real device.
   - **Emergency unlock:** «فتح مؤقت لـ ٥ دقائق», 2 times a day. The count goes up by 1 with Premium.
3. **Sign in with Apple** (optional), to keep circle membership across phones.
4. **Associated domains / universal links** for nicer invite links, if there's time. Not required for launch.

**15 January decision:** if the distribution entitlement hasn't arrived, ship v1 without the lock (the reader, plan, prayers, circles and streak still work on their own) and add the lock in an update. Hide the lock behind a feature flag from day one so this is a simple switch.

---

## 3. Screens and Arabic text (the owner to proofread)

Write in plain, warm Arabic that every Arab understands. Keep dialect for marketing only.

### Onboarding (6 screens, all skippable except the goal)
1. **Welcome**
   - Title: «اجعل القرآن أول ما تفتحه كل يوم»
   - Body: «تطبيقاتك المشتّتة تنتظر حتى تُنهي وِردك اليومي. بعدها يعود جوالك كما كان.»
   - Button: «ابدأ»
2. **Goal**
   - Title: «ما هدفك؟»
   - Options: «ختمة واحدة في رمضان» · «ختمتان» · «ثلاث ختمات» · «وِرد يومي ثابت (اختر عدد الصفحات)»
   - Outside Ramadan the default is a daily wird, with a choice of 2, 5, 10 or 20 pages.
3. **Plan preview**
   - «خطتك: ٢٠ صفحة يوميًا، أي ٤ صفحات بعد كل صلاة»
   - Button: «تمام»
4. **Choose apps** (Phase B; skipped if the lock is off)
   - Title: «اختر التطبيقات التي تُشغلك»
   - Note: «المكالمات لا تُقفل أبدًا. ويمكنك الفتح المؤقت في أي وقت.»
5. **Notifications**
   - «نذكّرك بالصلاة وبوِردك، بلطف وبلا إزعاج.»
6. **Paywall**
   - See below. Has a «لاحقًا» (later) button and **never forces payment.**

### Home («اليوم»)
- Progress ring: «وِرد اليوم: ١٢ / ٢٠ صفحة»
- Main button: «أكمل القراءة» (opens the reader at the last page read)
- Five prayer chips, each tapped to log the prayer, plus taraweeh and qiyam in Ramadan
- Streak: «٧ أيام متتالية»
- Circle summary: «حلقتك: ٣ من ٥ أنهوا وِردهم اليوم»
- During Ramadan, a top banner: «رمضان — اليوم ٥ من ٢٩»
- Last 10 nights: the banner changes to «العشر الأواخر», and on odd nights adds «لعلّها ليلة القدر».

### Reader
- Uthmani text page by page, with the page number, juz and surah name at the top
- At the end of today's portion: «أتممتَ وِرد اليوم — تقبّل الله» and a "your apps are now unlocked" message when the lock is on
- Settings: font size, a night theme, and the Tanzil credit

### Circle («حلقتي»)
- Members with today's progress bars
- Shared khatmah: a grid of the 30 juz showing who has each one and whether it's done
- Invite button: «ادعُ أهلك وأصحابك»
- WhatsApp message: «دعوة للانضمام إلى بيتنا في «ختمة البيت»، لنختم القرآن معًا في رمضان 🤍 الرمز: ABCD12 — [رابط]»

### Last 10 nights (free)
- Night prayer reminder at a time the user picks
- The du'a «اللهم إنك عفوٌّ تحب العفو فاعفُ عني» (رواه الترمذي), copied word for word from the source
- A simple checklist for each night: qiyam, Quran, du'a, sadaqah

### After Eid (Shawwal and the rest of the year)
- «صيام الست من شوال» tracker with 6 boxes
- «واصل بعد رمضان»: suggests dropping to a lighter daily wird (for example 5 pages) so the habit continues. This screen decides whether yearly subscribers keep using the app.

### Settings
- Prayer calculation method (automatic, can be changed), Hijri date adjustment (±1 day)
- Lock settings: apps, reset time, emergency unlocks
- «أيام إيقاف مؤقت»: pauses the lock and the streak. Neutral wording, no reason given.
- Subscription management, restore purchases, can't-afford option, privacy policy, terms, Tanzil credit

### Paywall
- Title: «ختمة البيت بلس»
- Benefits (tools only):
  - «قفل عدد غير محدود من التطبيقات»
  - «حلقات أكبر — حتى ٣٠ شخصًا»
  - «إحصاءات وأدوات (ويدجت) لشاشتك»
  - «جداول قفل مخصّصة»
- Plans:
  - **Yearly, SAR 99** (selected by default, with «الأوفر» badge), with a 7-day free trial (it was 3 days; the finish date needs three days of reading before it can be told, so the trial ended as it appeared)
  - **Monthly, SAR 29**, no trial
  - Apple converts prices to each country's currency. Only the Saudi price is set by hand.
- Small print: price, billing period and auto-renew in clear Arabic, plus «يمكنك الإلغاء في أي وقت من إعدادات Apple، قبل انتهاء التجربة بـ ٢٤ ساعة على الأقل.» Clear trial wording stops the "charged after I cancelled" 1-star reviews.
- Bottom link: «لا تستطيع الدفع؟ احصل عليه مجانًا»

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
| Wird completed on day 1 | > 40% of installs |
| Invites sent per circle creator | > 2 |
| Still completing the wird on day 7 | > 25% |

**Stop rule:** by Ramadan day 10, if paywall-to-purchase is below about 1% **and** invites aren't spreading, stop putting time into growth, write down what you learned, and move to STEP.

---

## 6. App Store listing (draft)
- **Name:** «ختمة البيت» (the current listing lives in the private appstore folder)
- **Subtitle:** «وِرد القرآن اليومي وخطة رمضان»
- **Keywords to cover:** ختمة، رمضان، ورد، قرآن، مصحف، قفل التطبيقات، صلاة، أذكار، حلقة، تحدي
- **Screenshots:** (1) the lock screen, (2) today's progress ring, (3) the shared khatmah grid, (4) the last 10 nights, (5) "4 pages after each prayer"

---

## 7. Dates

| Dates | Work |
|---|---|
| 7–14 Dec | A1–A5: reader, plan, progress, prayers, streak |
| 15–21 Dec | A6–A11: Hijri modes, circles, onboarding, paywall, can't afford, analytics. **Join Apple Developer as soon as money allows, then request every entitlement the same day.** |
| 22–31 Dec | Phase B lock on your own phone. Privacy policy and terms page. App Store listing. |
| 1–10 Jan | TestFlight with 15–20 testers: family, the local Arabic community, Arab users on X and Discord |
| 10–15 Jan | Fix bugs, submit to Apple. **15 Jan: lock in or out.** |
| 15–20 Jan | Approved and live |
| 5 Jan–7 Feb | Creator outreach. Posts go out 1–7 Feb, the week before Ramadan. |
| 8 Feb–9 Mar | Ramadan: watch the numbers in section 5 every day |

---

## 8. Still to decide
- ~~The final name.~~ Decided: «ختمة البيت». («ورد» on its own clashes with flower shops and Microsoft Word in search.)
- Whether the daily reset is after Fajr or at midnight. After Fajr is the default for now.
- Whether "swipe past after a few seconds" counts as reading, or only the explicit tap.
