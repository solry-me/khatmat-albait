# Phase B: the app lock (not built yet)

This folder holds the Screen Time lock. It is **not part of any target yet**, for two reasons:
- The Family Controls capability needs the paid Apple Developer Program. A free Apple ID can't sign it.
- TestFlight and the App Store need Apple to approve **Family Controls (Distribution)** for the app and for each extension.

## The day the developer account is approved
1. In the developer portal, register the App Group `group.app.baadwirdak`. Then request Family Controls (Distribution) for:
   - `app.baadwirdak.ios`
   - `app.baadwirdak.ios.shieldconfig`
   - `app.baadwirdak.ios.shieldaction`
   - `app.baadwirdak.ios.monitor`

   Request them all the same day. Waits run from 1 day to over a month.
2. Uncomment the Phase B targets in `project.yml` and run `xcodegen` (or `scripts/gen-project.sh`).
3. Set `FeatureFlags.lock = true` in `App/Model/AppSettings.swift`.
4. Test on a real iPhone. The simulator can't run Screen Time shields.

## How it works
- `LockController` (app):
  - Asks for Screen Time authorization with `AuthorizationCenter.shared.requestAuthorization(for: .individual)`.
  - Stores the user's `FamilyActivitySelection`.
  - Turns shields on with `ManagedSettingsStore().shield.applications/applicationCategories` until the wird is done, then clears them.
- `WirdMonitor` (DeviceActivityMonitor extension): re-applies the shields at the daily reset (after Fajr) using a repeating `DeviceActivitySchedule`.
- `ShieldConfig` (ShieldConfiguration extension): draws the lock screen, using the text from `Copy.Lock`:
  - Title: «باقي ٤ صفحات من وِردك»
  - Body: «هذا اختيارك، وجوالك يفتح بعد وِردك.»
  - Buttons: «فتح المصحف» and «طوارئ (٢ متبقية)»
- `ShieldActionHandler` (ShieldAction extension):
  - The primary button posts a local notification that opens the reader. Extensions can't open the app directly.
  - The secondary button grants an emergency unlock: the shield lifts for 5 minutes, twice a day.
- Every target shares today's progress through the App Group (`SharedProgress`).
