# The app lock: everything is built, only Apple's permission is left

Your chosen apps stay locked each day until today's reading is done. The code is complete, but it isn't in the App Store's build yet: Apple has to grant the **Family Controls** permission first, and until then a build that carries the lock can't be signed, and one that holds it asleep can be refused (App Review 2.5.19 allows no hidden or dormant features).

## Which build has it

The project that is generated decides, and nothing else. It sets two compilation conditions for every target at once: `LOCK` (the lock is compiled in) and `LOCK_ENTITLED` (it is the real one, `FeatureFlags.lockEntitled`).

| Build | Conditions | The lock |
|---|---|---|
| `project.yml`, Release: **the App Store** | none | None of it: no Screen Time framework, screen, setup step, tab or words |
| `project.yml`, Debug: the simulator, design screens and tests | `LOCK` | Simulated, on screens opened with `-screenshot` (not `+ship`) |
| `scripts/ci-phone.sh`: the copy for the owner's phone | `TEST_COPY LOCK` | Simulated, always (the owner asked where it was, 26 Dec 2026); its list of screens has Home without it, as the App Store gets it |
| `project.lock.yml` | `LOCK LOCK_ENTITLED` | The real one, with its three extensions and the entitlement |

`App/Lock/AppLock.swift` is the one place where the two apps part. The rest of the app asks `AppLock`, which is `LockController`, or `NoLock` where there is none. The lock's own files are compiled only with `LOCK`; outside them only the tab (`AppTab`, its light in `App/Design/TabLight.swift`, and `App/KhatmatAlBaitApp.swift`) and the setup step (`App/Onboarding/OnboardingFlow.swift`) say `#if LOCK`. A new line or word about the lock goes behind `FeatureFlags.lock`, which the App Store's build knows to be false while compiling, so it leaves them out.

`scripts/check_store_build.sh path/to/KhatmatAlBait.app` fails if a build links a Screen Time framework or holds the lock's names or words. CI runs it on a build made as for the App Store with `-f store=true`.

What people saved is read either way: the settings keep the lock's fields in every build (`lockEnabled`, a pause's `locks`), and the lock's own progress and chosen apps wait in the App Group.

## What's built

**The «القفل» tab** (`App/Lock/LockView.swift`)
- A status card: locked with the pages left and «متابعة القراءة», open once the reading is done, briefly open, or off. It has an on/off switch.
- The chosen apps, using Apple's picker. The free plan allows up to 3; Plus has no limit.
- A short unlock: 5 minutes, twice a day (three times with Plus).
- Before access is granted, a card explains that Apple asks twice.

**In Settings**: when the lock starts each day (after Fajr or at midnight), and «استراحة اليوم».

**Onboarding step** (`LockStep` in `App/Onboarding/LockStep.swift`): explains the lock before asking, then requests access and opens the picker.

**The app's side** (`App/Lock/LockController.swift`, `App/Model/AppModel+Lock.swift`): handles authorization and the chosen apps, and writes today's progress for the extensions. `AppModel.syncLock()` runs on every page read, at each day change, and on every setting change.

**Shared by the app and the extensions** (`Shared/`):
- `SharedProgress` holds today's pages, whether the lock is on, and the short unlocks.
- `LockShield` puts the shields up or down, starts short unlocks, and sets the daily schedule.
- `LockText` is what the extensions say.
- `AppGroup` is where all of it is kept. The widgets use it too, so it is in every build.

**Three extensions** (`Extensions/`), each a target embedded in the app:
- `LockScreen` is the screen over a locked app: the door icon, «المتبقّي من قراءة اليوم: ٩ صفحات», «فتح المصحف», and the short-unlock button.
- `LockAction` handles those buttons:
  - «فتح المصحف» sends a notification that opens the reader. iOS doesn't let a lock screen open an app directly.
  - The short-unlock button lifts the lock for 5 minutes.
- `LockMonitor` relocks at the daily reset and when a short unlock ends. Apple requires schedules of at least 15 minutes, so it uses a 15-minute interval whose warning fires at minute 5.

**The simulated lock** makes no Screen Time calls. Its three chosen apps have icons in `App/Lock/DemoApps.xcassets`, which Release builds leave out.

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
4. **Until approval arrives**, development signing already works on your own iPhone. Generate the project with the lock (`xcodegen --spec project.lock.yml` on a Mac), run it on the phone and test, and don't commit that project. The simulator can't run Screen Time.

## The day Apple says yes
1. Generate the project with the lock: `scripts/gen-project.sh lock` (on a Mac `xcodegen --spec project.lock.yml`). That is the whole switch; no Swift changes. Commit the project and `App/KhatmatAlBait.entitlements` as it leaves them, and from then on always generate with `lock`: without it the lock is gone again.
2. Go through the list below on a real iPhone.
3. Archive and upload. `scripts/check_store_build.sh` fails on this build, rightly: it is for the app without the lock. The copy from `scripts/ci-phone.sh` carries the three extensions from then on, so whoever signs it has to sign them too; TestFlight is simpler.
4. The store's page and screenshots may show the lock from then on: "+ship" screens do.
5. Before that build is out, `docs/privacy.html` says again, in both languages, that the chosen apps stay on the phone (the paragraph «قفل التطبيقات» was taken out; it is in git).

## Test on a real iPhone before release
- The page about Plus is built round the lock then (`AppsWaiting`): the owner, 26 Dec 2026: "there is quite litteraly no value the app provides without the lock".
- Switch on → Apple asks twice → choose 3 apps → open one: the lock screen shows the pages left.
- «فتح المصحف» sends a notification, and tapping it opens the reader at the bookmark.
- Short unlock: the app opens, then relocks after 5 minutes. The third try in a day is refused, or the fourth with Plus.
- Finish today's reading: the apps unlock immediately.
- Next day after Fajr: the apps are locked again and the short unlocks are back.
- «استراحة اليوم» unlocks for today. The phone app is never locked.

**15 January decision (from SPEC.md):** if the distribution approval hasn't arrived, ship without the lock (`project.yml`). Everything else works without it, and it can come in an update. Not the other way round: an update without the lock couldn't take down the shields of the one before it.

**Eid.** The reading lock is off on the days of Eid, but the daily schedule keeps running: with it switched off, a phone left closed stayed without its lock afterwards. `SharedProgress.quiet` carries those days from one reset to another (`AppModel.eidQuiet`): the chosen sighting's three, or all four that Eid could fall on until someone has chosen or the 29th's evening has passed with the app open. `shouldShield` drops only the reading shield inside them, so the monitor clears the shields on Eid and puts them back at the first reset after it.

**A phone left closed** locks with each day's own target: the app writes the plan's next seven (`SharedProgress.upcoming`), and the monitor takes one at each reset. A reset that fires within two minutes of the app registering the schedule (`registeredAt`: a cold launch, Fajr's minute moving) is not a new day: it keeps today's pages, unlocks and shields.

Try both on a phone once Family Controls is granted.
