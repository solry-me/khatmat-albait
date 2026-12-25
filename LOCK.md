# The app lock: everything is built, only Apple's permission is left

Your chosen apps stay locked each day until today's reading is done, and lock by themselves at each prayer's time. **The whole lock is Plus's** (owner, 26 Dec 2026): 7 days free, and free for whoever can't pay. Without Plus nothing locks, a pause begun by hand included. Someone who cancels is free of it the moment Plus stops, though they never open the app again (`SharedProgress.plusEnds`). The code is complete, but it isn't in the App Store's build yet: Apple has to grant the **Family Controls** permission first, and until then a build that carries the lock can't be signed, and one that holds it asleep can be refused (App Review 2.5.19 allows no hidden or dormant features).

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

What people saved is read either way: the settings keep the lock's fields in every build (`lockEnabled`, `prayerLock`, a pause's `locks`), and the lock's own progress and chosen apps wait in the App Group.

## What's built

**The «القفل» tab** (`App/Lock/LockView.swift`)
- Built as Home is: a painted scene at the hour, tinted glass cards over its ground, the main button over the tabs.
- The scene is the front wall of Home's house with apps in its little windows, behind frosted glass, and the lock between them in a ring that fills with the day's reading (`LockScene`). Open, the glass clears from the lock outwards, and at night the windows have their lamps lit. Its fourteen pictures are in `App/Lock/LockArt.xcassets`, made by `scripts/build_wall.py` from one painting and Home's own light.
- Over the sky, what the lock is doing, in a few words. The button is the one thing to do about it: «متابعة القراءة», «تسجيل الصلاة» at a prayer, or the permission Apple asks for twice.
- One card: the chosen apps (as many as wanted, with Apple's picker), two switches, each on its own («قفل حتى تكتمل قراءة اليوم», «قفل تلقائي عند كل صلاة»), and a short unlock while they are locked: 5 minutes, three times a day.
- Without Plus, the same scene plays a day in a few seconds, over what the lock does and the way to the page about Plus, at its prices.

**In Settings**: when the lock starts each day (after Fajr or at midnight), and «استراحة اليوم».

**Onboarding step** (`LockStep` in `App/Onboarding/LockStep.swift`): after the page about Plus, for whoever has just got it. It explains the lock before asking, then requests access and opens the picker.

**The app's side** (`App/Lock/LockController.swift`, `App/Model/AppModel+Lock.swift`): handles authorization and the chosen apps, and writes today's progress for the extensions. Apple's status is "[always `notDetermined`](https://developer.apple.com/documentation/familycontrols/authorizationcenter/authorizationstatus)" in a new run until access is asked for again, so what was last known holds until then, and the app asks each time it comes to the front in a new run; whoever has allowed it sees nothing. `AppModel.syncLock()` runs on every page read, at each day change, and on every setting change.

**Shared by the app and the extensions** (`Shared/`):
- `SharedProgress` holds today's pages, whether the lock is on, and the short unlocks.
- `LockedPrayer` is a prayer the apps lock for, and when iOS should call for it.
- `LockShield` puts the shields up or down, starts short unlocks, and sets the schedules.
- `LockText` is what the extensions say.
- `AppGroup` is where all of it is kept. The widgets use it too, so it is in every build.

**Three extensions** (`Extensions/`), each a target embedded in the app:
- `LockScreen` is the screen over a locked app: the door icon, «المتبقّي من قراءة اليوم: ٩ صفحات», «فتح المصحف», and the short-unlock button.
- `LockAction` handles those buttons:
  - «فتح المصحف» sends a notification that opens the reader. iOS doesn't let a lock screen open an app directly.
  - The short-unlock button lifts the lock for 5 minutes.
  - If nothing holds the apps any more and iOS hasn't called the monitor, any button opens them.
- `LockMonitor` relocks at the daily reset, at each prayer, and when a short unlock ends. Apple requires schedules of at least 15 minutes, so it uses a 15-minute interval whose warning fires at minute 5.

**The simulated lock** makes no Screen Time calls. Its three chosen apps have icons in `App/Lock/DemoApps.xcassets`, which Release builds leave out, and so does the App Store's build the wall while it has no lock (project.yml).

## At each prayer

1. **The app writes a week.** `PrayerWindow` (WirdCore) works out the windows ahead: from each adhan, as long as the person's own prayer pause, 15 minutes at least, and no further than the prayer's own time (Fajr ends at sunrise). A prayer already ticked has none, nor has a day of «استراحة اليوم». Eid has them: only the reading rests. `AppModel.syncLock` writes them again at each tick, page, setting, new day, and when Plus begins or ends.
2. **iOS is asked for five activities,** one for each prayer, daily, by hour and minute. With the new day, a short unlock and a pause that is eight of the twenty allowed. After each prayer the monitor asks for the next day's minute, from the week the app left, so the app can stay closed. A week after the app last ran, the prayers stop locking.
3. **No call is taken at its word.** Whichever call iOS makes, `LockShield.settle` works out from the clock and what the app left whether the apps are locked (`SharedProgress.shouldShield`). So calls can come late, twice or in any order.
4. **It opens** when the prayer is ticked (Home, the lock's card, the reminder's button, the end of a pause), when its time is up, or for five minutes with a short unlock. A short unlock works here too: otherwise the only quick way out would be to tick a prayer not prayed. If today's reading isn't done, its own lock goes on after the prayer's.

Of two prayers close together (far north), the later one is named. A pause begun by hand holds until it ends, whatever else.

**What Apple says** ([schedule](https://developer.apple.com/documentation/deviceactivity/deviceactivityschedule), [monitor](https://developer.apple.com/documentation/deviceactivity/deviceactivitymonitor), [center](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter)), read on 26 Dec 2026:
- The monitor is called when the phone is next *used* inside or after the hours, not at the minute itself.
- Stopping an activity whose hours are running also calls "ended". Developers report the same of replacing one.
- At least 15 minutes, at most a week, at most 20 activities for the app and its extensions together. Activities "too tightly scheduled" can be refused; Apple doesn't say how tight.
- Registered inside its hours, an activity starts at once.

Developers also report that schedules with a date in them are called unreliably, and that an "ended" call sometimes never comes. So the hours carry no date, repeat daily (a chain of single days would break for good on a day the phone wasn't touched), and end five minutes late with a warning at the true end: two chances to open.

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
5. Before that build is out, `docs/privacy.html` drops «عند توفّره» ("when available") from its paragraph about the lock, in both languages.

## Test on a real iPhone before release
- The page about Plus is built round the lock then (`AppsWaiting`): the owner, 26 Dec 2026: "there is quite litteraly no value the app provides without the lock".
- Switch on → Apple asks twice → choose 3 apps → open one: the lock screen shows the pages left.
- «فتح المصحف» sends a notification, and tapping it opens the reader at the bookmark.
- Short unlock: the app opens, then relocks after 5 minutes. The fourth try in a day is refused. Take one before the app is opened that day, then open it: the five minutes go on.
- Finish today's reading: the apps unlock immediately.
- Next day after Fajr: the apps are locked again and the short unlocks are back.
- «استراحة اليوم» unlocks for today. The phone app is never locked.
- Force-quit the app and open it again: the apps stay locked, the lock's page doesn't ask for the permission, and Apple's question doesn't come up. The same after ticking a prayer from its reminder with the app force-quit.
- Take the permission back in Settings and open the app: Apple asks once more; refused, the page asks for the permission and nothing is locked.
- Delete the app while the apps are locked: do they open? Developers report shields that stayed. If they do, someone who leaves the app is left locked out, and only Settings («مدة استخدام الجهاز») or installing it again helps.
- A new phone set up from a backup: does Apple ask again, and are the chosen apps still the right ones?

At each prayer («قفل تلقائي عند كل صلاة»; tests on Linux can't answer these):
- With the app closed and the phone in use at the adhan: how long until the apps lock, and until they open at the end? An app already open at that minute: is it covered?
- **Can the monitor ask iOS for new hours?** Leave the app closed for three days, then compare the minute of locking with the day's adhan. If it can't, the lock drifts by a minute or two a day, and opens up to five minutes late.
- Is the warning called at the true end? If not, the apps open five minutes late every time.
- Leave the phone untouched from before one adhan until after the next: the first prayer must not lock late, the second must lock.
- Tick the prayer from the reminder's button with the app closed: the apps open at once. Do it from Home, from the lock's card and at the end of a pause too.
- Two short unlocks in one prayer: the second lasts its full five minutes.
- The screen over the app when the time runs out while it is up: does it go by itself, and does «فتح» open the app?
- Isha across midnight, and turning the switch on after midnight while such an Isha still runs.
- Change the phone's time zone with the app closed: from the first call on, the lock follows the chosen city's times again.
- Two prayers minutes apart (choose Tromsø in winter): does iOS refuse one as "too tightly scheduled"?
- Fajr, with «يبدأ اليوم الجديد» set to Fajr: the new day and the prayer come at the same minute.

**15 January decision (from SPEC.md):** if the distribution approval hasn't arrived, ship without the lock (`project.yml`). Everything else works without it, and it can come in an update. Not the other way round: an update without the lock couldn't take down the shields of the one before it.

**Eid.** The reading lock is off on the days of Eid, but the daily schedule keeps running: with it switched off, a phone left closed stayed without its lock afterwards. `SharedProgress.quiet` carries those days from one reset to another (`AppModel.eidQuiet`): the chosen sighting's three, or all four that Eid could fall on until someone has chosen or the 29th's evening has passed with the app open. `shouldShield` drops only the reading shield inside them, so the monitor clears the shields on Eid and puts them back at the first reset after it.

**A phone left closed** locks with each day's own target: the app writes the plan's next seven (`SharedProgress.upcoming`), and the monitor takes one at each reset. A call for a day that is written already (`writtenAt`: a late call, a second one, or the hours asked for anew at a launch or as Fajr's minute moves) is not a new day: it keeps today's pages, unlocks and shields.

Try these two on a phone once Family Controls is granted.
