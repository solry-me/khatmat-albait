# The invitation's page: published, the app's link still off

Someone invited to a house gets a WhatsApp message. Today its link is `khatmatalbait://join/CODE`, which does nothing on a phone without the app. The page `docs/join.html` gives the message an ordinary https link instead: it shows the code, opens the app, offers the App Store, and says what to do on Android.

**Live since 24 December 2026** (the owner said yes): https://solry-me.github.io/khatmat-albait/join.html, served by GitHub Pages from `main`'s `docs/` folder, with `privacy.html` beside it. A change to either goes public when `main` is pushed. `FeatureFlags.invitePage` is still `false`, so the app sends the message it always has until step 6 is done.

## What was done, and what is left

Steps 1 to 4 are done.

1. **Bring this branch into `main`.** Pages will serve `main`'s `docs/` folder, all of it: `privacy.html` goes public at the same moment.
2. **Say so on the privacy page.** Add to «المشاركة» in `docs/privacy.html`, and move the date at its top:
   - «ويفتح رابط الدعوة صفحة تستضيفها GitHub، فترى عنوان الاتصال (IP) كأي موقع. ولا يصلها رمز البيت، ولا تحفظ الصفحة شيئًا.»
   - "An invitation's link opens a page hosted by GitHub, which sees your connection's IP address as any website does. The house's code never reaches it, and the page stores nothing."
3. **Turn Pages on:** the repo's Settings, Pages, "Deploy from a branch", `main`, `/docs`. Or: `gh api -X POST repos/solry-me/khatmat-albait/pages -f 'source[branch]=main' -f 'source[path]=/docs'`
4. **Open these three** and see that they load: `https://solry-me.github.io/khatmat-albait/join.html#K7Q2MXAF`, `…/join-night.jpg`, `…/privacy.html`.
5. **Try it on a real iPhone** (the list below).
6. **The day the app's record is made in App Store Connect,** before any review (Apple gives the number then, so version 1.0 can already carry the link), put its number at the end of the link with the class `store` in `docs/join.html` (`https://apps.apple.com/app/id` becomes `https://apps.apple.com/app/id1234567890`). The download part of the page appears by itself. No app update is needed.
7. **Set `FeatureFlags.invitePage = true`** (`App/Model/AppSettings.swift`) and make version 1.0 with it.

`scripts/set_store_id.sh THE_NUMBER` does steps 6 and 7 together, and `scripts/check_refs.py` fails if the app sends people to a page without the number.

Sending people to the page before step 6 is only useful to those who already have the app.

After the first invitation is sent, the address can't change: old messages keep pointing at it. The app finds the code after `join.html#` (`InviteCode.swift`). `scripts/check_refs.py` fails if the page's address or the codes it accepts stop matching the app's.

## What only a real phone can show

- WhatsApp makes the link tappable, with the picture, the title and the line under it.
- Tapping the **preview card**, not only the link, arrives with the code. The page has to name an address without a code for the preview (`og:url`), and WhatsApp doesn't say which of the two the card opens. If the code is lost, the page says it is written in the message.
- «فتح الدعوة في التطبيق» opens the join form with the code in it: from Safari, and from WhatsApp's own browser if that phone has it.
- The same tap **without** the app: Safari is expected to say the address is invalid. A page can't prevent that or find out first. It then says the app may not be on this phone yet.
- «نسخ الرمز», then a paste into «عندي رمز».
- The whole message pasted into «عندي رمز».
- The largest text size in the iPhone's settings, and VoiceOver reading the code letter by letter.

## Later: opening the app straight from the https link

Apple calls these universal links. With them, a tap on the message opens the app at once if it's installed, and this page if it isn't, with no error in between. Not built. They need:

1. **A paid Apple Developer membership,** for its Team ID and the Associated Domains capability on `app.khatmatalbait.ios`.
2. **The entitlement** `com.apple.developer.associated-domains` with `applinks:solry-me.github.io`, in `project.yml` and `project.lock.yml`, then `scripts/gen-project.sh`.
3. **A file at the root of the domain,** `https://solry-me.github.io/.well-known/apple-app-site-association`, over https and with no redirect. This repo can't hold it: its pages live under `/khatmat-albait/`. It needs a second public repo named `solry-me.github.io`, with an empty `.nojekyll` beside the folder (or GitHub leaves `.well-known` out). Or a domain of our own, chosen before the first invitation is sent.
   ```json
   {"applinks": {"details": [{"appIDs": ["TEAMID.app.khatmatalbait.ios"],
     "components": [{"/": "/khatmat-albait/join.html", "#": "?*"}]}]}}
   ```
   GitHub sends a file with no extension as `application/octet-stream`. Whether Apple accepts that from GitHub has to be tried.
4. **A few lines in `onOpenURL`** (`App/KhatmatAlBaitApp.swift`): the code is then in the link's fragment, not its path. `InviteCode` already reads the whole link.

Apple's guide: https://developer.apple.com/documentation/xcode/supporting-associated-domains
