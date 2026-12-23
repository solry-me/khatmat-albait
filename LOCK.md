# The app lock: everything is built, only Apple's permission is left

> **Building with or without the lock (19 Dec 2026).** The committed `KhatmatAlBait.xcodeproj` is
> generated from `project.yml`, which leaves the three lock extensions and the Family Controls
> entitlement out: without Apple's Family Controls *distribution* approval, an App Store build
> carrying them can't be signed. Once Apple approves, set `FeatureFlags.lockEntitled = true` and
> generate from `project.lock.yml` (`xcodegen --spec project.lock.yml`, or
> `scripts/gen-project.sh lock`), which reproduces the full project exactly.


Your chosen apps stay locked each day until today's reading is done. The code is complete and part of the build. It doesn't run yet because Apple has to grant the **Family Controls** permission first.

## What's built

**The «القفل» tab** (`App/Lock/LockView.swift`)
- A status card: locked with the pages left and «متابعة القراءة», open once the reading is done, briefly open, or off. It has an on/off switch.
- The chosen apps, using Apple's picker. The free plan allows up to 3; Plus has no limit.
- A short unlock: 5 minutes, twice a day (three times with Plus).
- Before access is granted, a card explains that Apple asks twice.

**In Settings**: when the lock starts each day (after Fajr or at midnight), and «إيقاف اليوم».

**Onboarding step** (`LockStep` in `App/Onboarding/OnboardingFlow.swift`): explains the lock before asking, then requests access and opens the picker.

**The app's side** (`App/Lock/LockController.swift`): handles authorization and the chosen apps, and writes today's progress for the extensions. `AppModel.syncLock()` runs on every page read, at each day change, and on every setting change.

**Shared by the app and the extensions** (`Shared/`):
- `SharedProgress` holds today's pages, whether the lock is on, and the short unlocks.
- `LockShield` puts the shields up or down, starts short unlocks, and sets the daily schedule.

**Three extensions** (`Extensions/`), each a target embedded in the app:
- `LockScreen` is the screen over a locked app: the door icon, «باقي ٩ صفحات من قراءة اليوم», «فتح المصحف», and the short-unlock button.
- `LockAction` handles those buttons:
  - «فتح المصحف» sends a notification that opens the reader. iOS doesn't let a lock screen open an app directly.
  - The short-unlock button lifts the lock for 5 minutes.
- `LockMonitor` relocks at the daily reset and when a short unlock ends. Apple requires schedules of at least 15 minutes, so it uses a 15-minute interval whose warning fires at minute 5.

**The switch:** `FeatureFlags.lockEntitled` in `App/Model/AppSettings.swift`. While it's `false`, the app makes no Screen Time calls, and the lock screens only appear in screenshot builds, running on a simulated lock.

## What's left: Apple's permission (the owner)
1. **Join the Apple Developer Program** (US$99 a year). You need it anyway to publish.
2. **Register the App Group** `group.app.khatmatalbait` in the developer portal (Identifiers → App Groups). The widgets need it too, so do this for the first release even without the lock. Then add it to these five identifiers:
   - `app.khatmatalbait.ios`
   - `app.khatmatalbait.ios.widgets` (the widgets; no Family Controls)
   - `app.khatmatalbait.ios.lockscreen`
   - `app.khatmatalbait.ios.lockaction`
   - `app.khatmatalbait.ios.lockmonitor`
3. **Request Family Controls (Distribution)** for the app and the three lock identifiers (not the widgets), all on the same day: https://developer.apple.com/contact/request/family-controls-distribution
   - Say the app helps people read the Quran daily by locking the apps they choose until their reading is done.
   - It's for personal use: `.individual` authorization, not parental control.
   - Approval takes from a day to over a month.
4. **Until approval arrives**, development signing already works on your own iPhone. Switch `lockEntitled` to `true` in a local build and test on the phone. The simulator can't run Screen Time.
5. **When approval arrives**, set `FeatureFlags.lockEntitled = true`, archive, and upload.

## Test on a real iPhone before release
- Switch on → Apple asks twice → choose 3 apps → open one: the lock screen shows the pages left.
- «فتح المصحف» sends a notification, and tapping it opens the reader at the bookmark.
- Short unlock: the app opens, then relocks after 5 minutes. The third try in a day is refused, or the fourth with Plus.
- Finish today's reading: the apps unlock immediately.
- Next day after Fajr: the apps are locked again and the short unlocks are back.
- «إيقاف اليوم» unlocks for today. The phone app is never locked.

**15 January decision (from SPEC.md):** if the distribution approval hasn't arrived, ship with `lockEntitled = false`. Everything else works without the lock, and the lock can switch on in an update.

**Eid (r34 #4), fixed 21 Dec 2026.** The app used to switch the lock off on 1–3 Shawwal (and on any day with no
target), which stopped the daily schedule: a phone left closed after Ramadan's last day shielded on Eid morning, and
one opened on Eid never locked again until the app was reopened. Now the daily schedule stays on whenever the lock is
enabled, and `SharedProgress.quiet` carries the Eid days as reset-to-reset intervals (`AppModel.eidQuiet`): the chosen
sighting's three days, or before anyone chose, all four days Eid could fall on. `shouldShield` drops only the reading
shield inside them, so the monitor clears shields on Eid and puts them back at the first reset after it. Once the
29th's evening has passed and the app is open, its own calendar decides the three days (r42). The app also writes the
plan's target for the next seven days (`SharedProgress.upcoming`), which the monitor takes at each reset, so a phone
left closed after Eid doesn't lock with Ramadan's target. And a reset that fires within two minutes of the app
registering the schedule (`registeredAt`: a cold launch, Fajr's minute moving) is not a new day: it keeps today's
pages, unlocks and shields (r42 #6). Verify all of this on a device once Family Controls is granted.
