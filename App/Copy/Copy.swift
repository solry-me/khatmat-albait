import Foundation
import WirdCore

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ كل نصوص التطبيق في ملف واحد — للمراجعة اللغوية بسهولة.                    │
// │ All app text lives here so the owner can proofread it in one place.      │
// │ Religious text (du'a, dhikr) must be copied word for word with a source. │
// │ Wording is gender-neutral (verbal nouns, first person, unvowelled ك):     │
// │ reviewers complain when apps only ever address men.                      │
// └──────────────────────────────────────────────────────────────────────────┘

enum Copy {
    static let appName = "ختمة البيت"
    static let tagline = "قرآنك كل يوم، وختمة مع أهلك"

    enum Common {
        static let start = "لنبدأ"
        static let next = "التالي"
        static let ok = "تمام"
        static let later = "لاحقًا"
        static let skip = "تجاوُز"            // a verbal noun; «تخطّي» reads as a feminine imperative
        static let done = "تمّ"
        static let cancel = "إلغاء"
        static let close = "إغلاق"
        static let save = "حفظ"
        static let edit = "تعديل"
        /// Exact 1/2 have their own forms; larger counts follow their last two digits.
        /// Endings 00–02 take the unmarked singular: ١٠٠ يوم, ١٠٦ أيام, ١١١ يومًا.
        static func counted(_ n: Int, one: String, two: String, plural: String,
                            singular: String, countedSingular: String? = nil) -> String {
            if n == 1 { return one }
            if n == 2 { return two }
            let ending = n % 100
            let noun = (3...10).contains(ending) ? plural :
                (ending < 3 ? singular : (countedSingular ?? singular))
            // A no-break space: a count never ends one line with its noun on the next («٢١ |
            // صفحة» at large text, r32).
            return "\(n.ar)\u{00A0}\(noun)"
        }
        /// A price (or any short figure) kept on one line: StoreKit's «٩٩ ر.س» has a plain space.
        static func unbroken(_ s: String) -> String { s.replacingOccurrences(of: " ", with: "\u{00A0}") }
        static func pages(_ n: Int, afterPreposition: Bool = false) -> String {
            counted(n, one: "صفحة واحدة", two: afterPreposition ? "صفحتين" : "صفحتان",
                    plural: "صفحات", singular: "صفحة")
        }
        static func days(_ n: Int) -> String {
            counted(n, one: "يوم واحد", two: "يومان", plural: "أيام", singular: "يوم", countedSingular: "يومًا")
        }
        static func people(_ n: Int) -> String {
            counted(n, one: "شخص واحد", two: "شخصان", plural: "أشخاص", singular: "شخص", countedSingular: "شخصًا")
        }
    }

    enum Onboarding {
        static let welcomeTitle = "القرآن أولًا،\nثم جوالك"
        /// Until the lock ships, the welcome promises only what the app does.
        static let welcomeTitleNoLock = "قرآنك كل يوم،\nبعد كل صلاة"
        static let welcomeBody = "صفحات قليلة بعد كل صلاة، وتذكير لطيف، وختمة تجمع أهل البيت."
        static let welcomeBodyWithLock = "تطبيقاتك المُلهية تنتظر حتى يكتمل وِرد اليوم. بعدها يعود جوالك كما كان."
        static let welcomeFree = "المصحف والتذكير وبيت العائلة مجانًا. وبلس اشتراك اختياري لأدوات إضافية."

        static let goalTitle = "ما هدفك؟"
        static let goalRamadanTitle = "ختمة في رمضان أم وِرد يومي ثابت؟"
        static let goalSubtitle = "يمكنك تغييره في أي وقت."
        static let goalSubtitleFamily = "هذا وِردك الشخصي، ولكلٍّ منكم نصيبه من الختمة المشتركة."
        static let goalOneKhatmah = "ختمة واحدة في رمضان"
        static let goalTwoKhatmahs = "ختمتان"
        static let goalThreeKhatmahs = "ثلاث ختمات"
        static let goalDaily = "وِرد يومي ثابت"
        static let goalDailyHint = "عدد الصفحات يوميًا"
        static func khatmahsBy(_ n: Int) -> String {
            if n == 3 { return goalThreeKhatmahs }
            return Common.counted(n, one: goalOneKhatmah, two: goalTwoKhatmahs,
                                  plural: "ختمات", singular: "ختمة")
        }

        static let planTitle = "خطتك"
        static func planLine(_ pages: Int) -> String { "\(Common.pages(pages)) يوميًا" }
        static func planLineRamadan(_ pages: Int) -> String { "في رمضان: \(Copy.Common.pages(pages)) يوميًا" }
        /// Before Ramadan the plan's first lines are about now: the light warm-up, then when the khatmah starts.
        static func readyRamadan(_ days: Int) -> String { "٥ صفحات يوميًا استعدادًا لرمضان. بعد \(inDays(days)) يبدأ الشهر وتبدأ الختمة من الفاتحة تلقائيًا." }
        static func planSplit(_ perPrayer: Int) -> String { "أي \(Common.pages(perPrayer)) بعد كل صلاة" }
        static func planSplitUneven(_ min: Int, _ max: Int) -> String { "عدد الصفحات بعد كل صلاة: \(min.ar)–\(max.ar)" }
        static let planReassure = "إن فاتك يوم، نوزّع الباقي على الأيام القادمة بهدوء."

        static let appsTitle = "التطبيقات التي تُشغلك"
        static let appsNote = "المكالمات لا تُقفل أبدًا، ويمكن الفتح المؤقت لخمس دقائق مرتين في اليوم."

        static let locationTitle = "ما مدينتك؟"
        static let locationBody = "لنحسب مواقيت الصلاة ونوزّع وِردك على الصلوات."
        static let useMyLocation = "تحديد موقعي"
        static let pickCity = "اختيار المدينة"

        static let notifyTitle = "تذكير لطيف"
        static let notifyBody = "نذكّرك بالصلاة وبوِردك بلطف، من دون إزعاج."
        static let plusTitle = "التطبيق مجاني، وبلس اختياري"
        static let plusFreeHeader = "مجاني دائمًا"
        /// What stays free: one short sentence, then its limits in a quieter line.
        static let plusFreeLead = "المصحف وخطة القراءة والتذكير وبيت العائلة مجانًا دائمًا."
        static let plusFreeLimits = "بيت واحد حتى ١٠ أشخاص، والعشر الأواخر وشوّال."
        static let plusFreeLimitsWithLock = "قفل حتى ٣ تطبيقات، وبيت واحد حتى ١٠ أشخاص، والعشر الأواخر وشوّال."
        static let plusPaidHeader = "بلس"
        static let startFree = "البدء مجانًا"
        /// The quiet choice beside «البدء مجانًا»: named for Plus, so the two never both say free.
        static func tryPlus(_ duration: String) -> String { "تجربة بلس لمدة \(duration)" }
        static let notifyAllow = "تفعيل التذكير"
    }

    enum Home {
        static let title = "اليوم"
        /// Tab bar label (the owner's tab names: home, lock, family).
        static let tab = "الرئيسية"
        static let continueReading = "متابعة القراءة"
        static let startReading = "بدء وِرد اليوم"
        static let readMore = "المزيد من القراءة"
        /// "٦ من ٢١": words, not a slash, so it can't be read backwards in a right-to-left line.
        static func progress(_ read: Int, _ target: Int) -> String { "\(read.ar) من \(target.ar)" }
        static let wirdLabel = "وِرد اليوم"
        // Dates, not counts: «أسبوعًا» didn't say the finish moves past Eid, and the card had two
        // different 18s, days left and pages a day (r33).
        static func catchUpTitle(_ perDay: Int, until: String) -> String {
            "وزّعنا ما فات على الأيام الباقية: \(Common.pages(perDay)) يوميًا حتى \(until)."
        }
        static func finishMoved(until: String) -> String { "موعد الختمة الآن \(until)." }
        static func catchUpLighter(_ perDay: Int, until: String) -> String { "إتمام الختمة في \(until): \(Common.pages(perDay)) يوميًا" }
        static func pagesLeft(_ n: Int) -> String { "المتبقّي: \(Common.pages(n))" }
        static let wirdDone = "اكتمل وِرد اليوم"
        /// Asked when a prayer is tapped before its time (it can still be logged, for joining prayers).
        static func earlyPrayerTitle(_ slot: PrayerSlot) -> String { "لم يدخل وقت صلاة \(Prayer.name(slot)) بعد" }
        static let earlyPrayerBody = "يمكن تسجيلها الآن لمن جمعها مع ما قبلها، كالمسافر."
        static let earlyPrayerLog = "تسجيلها الآن"
        static let accepted = "تقبّل الله"
        static func pagesToday(_ n: Int) -> String { "\(Common.pages(n)) اليوم" }
        static func streak(_ n: Int) -> String {
            switch n {
            case 0: return startToday
            default: return Common.counted(n, one: "يوم واحد", two: "يومان متتاليان",
                                          plural: "أيام متتالية", singular: "يوم متتالٍ", countedSingular: "يومًا متتاليًا")
            }
        }
        static let startToday = "نبدأ اليوم"
        /// A day with no pages set (no goal yet, or a goal already finished).
        static let noWirdToday = "لا وِرد محدّد اليوم"
        /// After a finished khatmah (in Ramadan once it's read early, or any time after): a light
        /// daily wird keeps the habit, with one button for it.
        static let khatmahDoneLight = "تمّت الختمة. وِرد خفيف يحفظ العادة"
        /// The daily choice once the plan is finished: secondary, under the reading row (r36 #8).
        static let lightWird = "بدء وِرد يومي من \(Common.pages(5))"
        /// Eid and Shawwal with the Ramadan khatmah unfinished: what's left of it, the way into
        /// «إكمال ختمة رمضان». Two rounds say «ختمتَي». New: the owner proofreads.
        static func ramadanLeftover(_ pages: Int, rounds: Int = 1) -> String {
            let plan = rounds == 1 ? "ختمة رمضان" : (rounds == 2 ? "ختمتَي رمضان" : "ختمات رمضان")
            return "بقيت \(Common.pages(pages)) من \(plan)"
        }
        static let restToday = "استراحة من الوِرد اليوم"
        static let pausedToday = "اليوم استراحة من الوِرد، ومواظبتك محفوظة"
        static let khatmahTitle = "ختمتك"
        /// Before Ramadan, on the warm-up: the khatmah card says what is coming, not warm-up
        /// progress that 1 Ramadan would take back to zero (r33).
        static let ramadanKhatmahTitle = "ختمة رمضان"
        static let ramadanKhatmahStarts = "تبدأ من الفاتحة في أول يوم من رمضان."
        static func khatmahFinish(_ day: Int, month: String) -> String { "موعد الختمة: \(day.ar) \(month)" }
        /// Parts read out of every part in the plan: «قرأت ١٢ من ٣٠ جزءًا», or «من ٦٠» for two
        /// khatmahs, so the words match the bar under the same title.
        static func juzRead(_ done: Int, of total: Int) -> String { "قرأت \(done.ar) من \(total.ar) جزءًا" }
        static func khatmahRemaining(_ pages: Int) -> String { "بقيت \(Common.pages(pages)) لإتمام الختمة" }
        static let continueRemaining = "متابعة الصفحات المتبقّية"
        static let readOnPaper = "قرأتُها من المصحف الورقي"
        static let confirmPaperTitle = "هل قُرئت كل الصفحات المتبقّية من المصحف الورقي؟"
        static let confirmPaperBody = "تُحتسب هذه الصفحات للختمة فقط، ولا تُضاف إلى وِرد اليوم."
        static let confirmPaper = "تأكيد إتمام الختمة"
        static func continueFrom(_ name: String) -> String { "المتابعة من \(Reader.sura(name))" }
        static func afterPrayer(_ name: String) -> String { "بعد \(name)" }
        static let prayersTitle = "صلوات اليوم"
        // VoiceOver: a prayer in the day card (its name, time and the pages after it, then its state).
        static func prayerStep(_ name: String, time: String, pages: Int) -> String {
            pages > 0 ? "\(name) \(time)، \(Common.pages(pages)) بعدها" : "\(name) \(time)"
        }
        static let prayed = "سُجّلت الصلاة"
        static let prayerNow = "وقتها الآن"
        static func prayerHint(prayed: Bool) -> String { prayed ? "إلغاء تسجيل الصلاة" : "تسجيل الصلاة" }
        static let afterEachPrayer = "بعد كل صلاة"
        static let afterSelectedPrayers = "بعد الصلوات المختارة"
        static let unlockedNote = "تطبيقاتك مفتوحة الآن"
        static let lockedNote = "تطبيقاتك تنتظر إتمام وِردك"
        static let andAppsOpen = " ثم تُفتح تطبيقاتك"
        /// Behind on the khatmah: today's count already includes catching up.
        static let withCatchUp = "، مع تعويض ما فات"
    }

    /// «وقفة للصلاة»: the pray button, the pause's length, the pause itself, and its end.
    /// New: the owner proofreads.
    enum Pause {
        static let title = "وقفة للصلاة"
        static func subtitle(_ slot: PrayerSlot?) -> String {
            slot.map { "صلاة \(Prayer.name($0))، بلا عجلة" } ?? "صلاة بلا عجلة"
        }
        /// The big button on Home.
        static func button(_ slot: PrayerSlot?) -> String {
            slot.map { "وقفة لصلاة \(Prayer.name($0))" } ?? title
        }
        static func dated(_ title: String, date: String) -> String { "\(title) · \(date)" }
        static func confirm(_ slot: PrayerSlot) -> String { "تأكيد صلاة \(Prayer.name(slot))" }
        static let dismissConfirmation = "إغلاق بلا تسجيل"
        static let running = "وقفتك مستمرة"
        static let howLong = "ما مدّة الوقفة؟"
        static let howLongLocks = "تبقى تطبيقاتك مقفلة طوالها"
        static let howLongCalm = "وقت يكفي للوضوء والصلاة بهدوء"
        static func minutes(_ n: Int) -> String {
            Common.counted(n, one: "دقيقة واحدة", two: "دقيقتان", plural: "دقائق", singular: "دقيقة")
        }
        static func apps(_ n: Int) -> String {
            Common.counted(n, one: "تطبيق واحد", two: "تطبيقان", plural: "تطبيقات", singular: "تطبيق", countedSingular: "تطبيقًا")
        }
        static func locksNote(_ n: Int) -> String { "القفل أثناء الصلاة: \(apps(n))" }
        static let noLockNote = "القفل غير مفعّل، فتبقى التطبيقات مفتوحة أثناء الوقفة"
        static let begin = "بدء الوقفة"
        static let shortest = "أقصر وقفة ١٥ دقيقة، ليُعيد iOS فتح التطبيقات في الموعد."
        static let activeTitle = "وقفتك"
        static let untilEnd = "حتى تنتهي الوقفة"
        static let steps = ["هدوء", "وضوء", "صلاة"]
        /// VoiceOver: which of the three steps the pause is at.
        static func stepNow(_ step: String) -> String { "الآن: \(step)" }
        static func locked(_ n: Int) -> String { "التطبيقات المقفلة: \(n.ar)" }
        static let lockedUntilReading = "تبقى التطبيقات مقفلة حتى يكتمل وِرد اليوم"
        static let finish = "أنهيتُ صلاتي"
        static let ended = "انتهت الوقفة"
        static func logged(_ slot: PrayerSlot?) -> String {
            slot.map { "سُجّلت صلاة \(Prayer.name($0))" } ?? "انتهت الوقفة"
        }
        static let appsOpen = "عادت تطبيقاتك"
    }

    enum Season {
        static func ramadanDay(_ day: Int, _ length: Int) -> String { "رمضان — اليوم \(day.ar) من \(length.ar)" }
        /// Days of Ramadan left after today (the date line already says which day it is).
        static func ramadanLeft(_ n: Int) -> String {
            n == 0 ? "آخر يوم من رمضان" : "بقي \(Common.days(n)) من رمضان"
        }
        static let lastTen = "العشر الأواخر"
        static let maybeQadr = "لعلّها ليلة القدر"
        /// Even nights of the last ten, on Home's way into the nights' page.
        static func lastTenNight(_ n: Int) -> String { "\(night(n)) من العشر الأواخر" }
        static func night(_ n: Int) -> String { "ليلة \(n.ar)" }
        static func preRamadan(_ days: Int) -> String { days == 1 ? "رمضان غدًا" : "رمضان بعد \(Copy.Onboarding.inDays(days))" }   // genitive: بعد يومين
        static let preRamadanBody = "عادة صغيرة من الآن، ليأتي رمضان والقلب مستعد."
        static func eid(_ day: Int) -> String { "عيدكم مبارك" }
        static let eidBody = "تقبّل الله منا ومنكم"
        /// The evening of 29 Ramadan: tomorrow is Eid or the 30th, as the moon is sighted.
        static let eidMoon = "ليلة العيد إن ثبتت رؤية الهلال"
        static let possibleEid = "قد يكون العيد غدًا إن ثبتت رؤية الهلال"
        static let moonNotSeen = "لم تثبت الرؤية: رمضان ٣٠ يومًا"
        static let moonSeen = "ثبتت الرؤية: العيد غدًا"
        static let eidTomorrow = "غدًا عيد الفطر"
        static let ramadanTomorrow = "غدًا ٣٠ رمضان"
        static let eidToday = "اليوم عيد الفطر"
        static let ramadanToday = "اليوم ٣٠ رمضان"
        static let moonChange = "تغيير"
        static let moonChangeLabel = "تغيير موعد العيد"
        static let shawwal = "شوّال"
    }

    enum Reader {
        static let tab = "المصحف"
        static let showTabs = "إظهار شريط التبويب"
        static func spokenVerse(_ n: Int, _ body: String) -> String { "الآية \(n.ar)، \(body)" }
        static let currentVerse = "الآية الحالية"
        static let startHere = "تبدأ القراءة من هذه الآية."
        static let continueBasmala = "متابعة"
        static let basmalaHint = "يُنتقل إلى أول آية بإجراء «متابعة»."
        static func page(_ n: Int) -> String { "صفحة \(n.ar)" }
        static func juz(_ n: Int) -> String { "الجزء \(n.ar)" }
        /// «ختمة البيت» is the app's name; the house's khatmah is «الختمة المشتركة» (r30).
        static func familyPart(_ n: Int) -> String { "\(juz(n)) من الختمة المشتركة" }
        static let versesDone = "تمّت قراءة الآيات"
        static let partDone = "تمّ الجزء"
        /// The family part open in the reader stopped being yours: the page stays put (r36 #4).
        static let partMoved = "تغيّر توزيع الأجزاء"
        static let familyFinished = "تمّت الختمة المشتركة، الحمد لله"
        static let backToFamily = "العودة إلى العائلة"
        static func sura(_ name: String) -> String { "سورة \(name)" }
        static let markRead = "قرأتُ هذه الصفحة"
        static let marked = "قُرئت"
        static let doneTitle = "اكتمل وِرد اليوم — تقبّل الله"
        static let doneUnlocked = "تطبيقاتك مفتوحة الآن."
        static let keepReading = "متابعة القراءة"
        static let toHome = "العودة إلى الرئيسية"
        static let backHome = "العودة"
        static let khatmahDone = "تمّت الختمة — تقبّل الله"
        static let khatmahBody = "ما أجمل البدء بختمة جديدة."
        static let fontSize = "حجم الخط"
        static let theme = "المظهر"
        static let themeAuto = "تلقائي"
        static let themePaper = "ورقي"
        static let themeNight = "ليلي"
        static let source = "نصّ المصحف من مشروع تنزيل (tanzil.net) — برواية حفص عن عاصم، بالرسم العثماني."
        static func todayCounter(_ read: Int, _ target: Int) -> String { "\(read.ar) من \(target.ar)" }
        // Verse cards (new: proofread).
        static let suraIndex = "الفهرس"
        static let indexSuras = "السور"
        static let indexParts = "الأجزاء"
        static let indexSearch = "اسم السورة أو رقم الصفحة"
        static let indexNothing = "لا نتائج. يمكن البحث باسم السورة، أو برقم الصفحة أو الجزء."
        /// Under a juz in the index: where it opens.
        static func juzOpens(_ sura: String, page n: Int) -> String { "من سورة \(sura)، \(page(n))" }
        /// At a page's end in the verse reader: one tap for the whole page, or for what is left of the
        /// sura or the part when it stops mid-page.
        static func markPage(_ n: Int) -> String { "قرأتُ \(page(n))" }
        static let markToSuraEnd = "قرأتُ إلى آخر السورة"
        static let markToHere = "قرأتُ إلى هنا"
        static func suraProgress(_ read: Int, _ total: Int) -> String { "\(read.ar) من \(ayas(total, afterPreposition: true))" }
        static let suraDone = "تمّت السورة"
        /// VoiceOver: a sideways swipe moves focus there, so the hint names the action instead.
        static let markVerseVoiceOverHint = "تُسجَّل قراءتها بإجراء «قرأتُها»."
        static let markVerse = "قرأتُها"
        static let unmarkVerse = "تراجُع"
        static let nextSura = "السورة التالية"
        static func ayas(_ n: Int, afterPreposition: Bool = false) -> String {
            Common.counted(n, one: "آية واحدة", two: afterPreposition ? "آيتين" : "آيتان", plural: "آيات", singular: "آية")
        }
        static let layout = "طريقة العرض"
        static let layoutVerses = "آيةً آيةً"
        static let layoutPages = "صفحات المصحف"
        static let settings = "إعدادات القراءة"
        static func todayPages(_ read: Int, _ target: Int) -> String { "اليوم \(read.ar) من \(Common.pages(target, afterPreposition: true))" }
        /// While reading a family part: the count beside it is still the personal day's (r31).
        static func personalToday(_ read: Int, _ target: Int) -> String { "الوِرد الشخصي: \(read.ar) من \(Common.pages(target, afterPreposition: true))" }
        static let personalLabel = "الوِرد الشخصي"
        static let readTitle = "الآيات المقروءة"
        static let readHint = "سحب الآية جانبًا يُلغي علامة القراءة."
    }

    enum Circle {
        static let title = "البيت"
        /// Tab bar label and the Home section that leads to it.
        static let tab = "العائلة"
        static let invite = "دعوة الأهل والأصحاب"
        static func inviteMessage(code: String, link: String) -> String {
            "دعوة للانضمام إلى بيتنا في «ختمة البيت»، لنختم القرآن معًا في رمضان 🤍 الرمز: \(code) — \(link)"
        }
        static let khatmahTitle = "الختمة المشتركة"
        static func juzDone(_ done: Int) -> String { "\(done.ar) من ٣٠ جزءًا" }
        static let todayTitle = "وِرد اليوم"
        static let createTitle = "بيت جديد"
        /// The Family tab before there is a house: not "بيت جديد" too, which the create sheet opens with
        /// right over it.
        static let emptyTitle = "بيت العائلة"
        static let createBody = "بيت يجمع الأهل أو الأصحاب. نوزّع الأجزاء الثلاثين بينكم، ويرى كلٌّ منكم تقدّم الآخرين."
        static let createButton = "إنشاء البيت"
        static let joinButton = "عندي رمز"
        static let joinAction = "الانضمام"
        // Each field has its name above it (it stays while typing) and an example inside.
        static let nameLabel = "اسم البيت"
        static let namePlaceholder = "مثلًا: عائلة أبي خالد"
        static let yourNameLabel = "اسمك كما يراه أهلك"
        static let yourName = "اسمك"
        /// Under an empty name: says the button waits for it, kindly.
        static let yourNameHint = "نحتاج اسمًا أو لقبًا يعرفه أهل البيت."
        static let dedicationLabel = "إهداء الختمة (اختياري)"
        static let dedicationPlaceholder = "مثلًا: لروح الوالد رحمه الله"
        static let shareCard = "مشاركة بطاقة البيت"
        static let cardFooter = "تنزيل «ختمة البيت» من App Store ثم إدخال الرمز"
        static let codeLabel = "رمز البيت"
        static let you = "أنت"
        static let redistribute = "إعادة توزيع الأجزاء"
        static let joinSoon = "يتطلّب الانضمام بالرمز اتصالًا بالخادم، وسيُتاح قريبًا."
        static let joinFailed = "لم نجد بيتًا بهذا الرمز، أو اكتمل عدد أفراده. يُرجى التحقّق من الرمز والمحاولة مرة أخرى."
        static let unmatched = "لم تُستعد بيانات البيت. يُرجى التحقّق من العضوية."
        static let leaveNotSaved = "تعذّر حفظ طلب المغادرة. يُرجى إعادة المحاولة قبل إغلاق التطبيق."
        static let storageFailed = "تعذّر الوصول إلى بيانات البيت. يُرجى فتح التطبيق من جديد."
        static let connectionLost = "انقطع ارتباط هذا الجهاز بالبيت. يمكن الانضمام من جديد برمز البيت."
        static let nameTooLong = "الاسم طويل جدًا. يُرجى اختصاره."
        static let offline = "تعذّر الاتصال الآن. حُفظت تغييرات الأجزاء للمحاولة التالية."
        static let rejected = "تعذّر حفظ أحد التغييرات، فأُلغي. يُرجى المحاولة مرة أخرى."
        static func members(_ n: Int, _ limit: Int) -> String { "\(n.ar) من \(limit.ar)" }
        static let nextJuz = "جزؤك التالي"
        static let readJuz = "قراءة الجزء"
        /// Says where it was read, so it can't be taken for «قراءة الجزء» above it (r26).
        static let markJuzRead = "قرأته من المصحف الورقي"
        /// «مراجعة» reads as revising memorised parts in a Quran app; this is the list of them.
        static let reviewParts = "أجزاؤك"
        static let finishRoundTitle = "بهذا الجزء تكتمل الختمة المشتركة"
        static let confirmPaper = "تأكيد إتمام الختمة"
        static let undo = "تراجُع"
        static let release = "أتركه لغيري"
        static let take = "أتولّى هذا الجزء"
        static let takeNote = "الجزء من نصيبك، والختمة للجميع."
        /// Taking a part a relative holds: their name, and a question before it moves (r36 #5).
        static func transferTitle(_ juz: Int) -> String { "نقل \(Reader.juz(juz)) إليّ؟" }
        static func transferNote(_ name: String) -> String { "سينتقل الجزء من \(name) إليّ." }
        /// Inside the transfer question, whose title and button already say «إليّ» (r38).
        static func transferHolder(_ name: String) -> String { "الجزء الآن مع \(name)." }
        static let transferConfirm = "نقل الجزء إليّ"
        /// Details, only while some unfinished part has no one: so it isn't missed.
        static let freeParts = "أجزاء متاحة"
        static let autoNote = "يُحسب الجزء تلقائيًا عند قراءة آياته، هنا أو في وِرد اليوم."
        static let yours = "جزؤك"
        static func with(_ name: String) -> String { "مع \(name)" }
        static func pageRange(_ from: Int, _ to: Int) -> String { "من صفحة \(from.ar) إلى \(to.ar)" }
        static let legendRead = "مقروء"
        static let legendMine = "أجزاؤك"
        static let legendFree = "متاح لمن يريده"
        static let allMineDone = "أتممت أجزاءك، ما شاء الله"
        static let helpBody = "بقيت للأهل أجزاء، والمساعدة بجزء تُقرّبنا من الختمة."
        static let helpButton = "أساعد"
        static let khatmahAlmost = "الختمة تكتمل بكم."
        static let privacy = "يرى أهل البيت اسمك وأجزاءك وصفحات وِردك اليوم. صلاتك تبقى لك."  // the same pages and target go to each of your houses (zero on a paused day)
        static let houses = "بيوتي"
        static let newHouse = "إنشاء بيت جديد"
        /// Under «بيوتي» on the free plan, once its one house exists.
        static let housesFree = "بيت واحد مجانًا، وحتى ١٠ بيوت مع بلس."
        /// Under «بيوتي» at Plus's ceiling.
        static let housesFull = "١٠ بيوت، وهو الحدّ الأقصى."
        static let houseLimit = "اكتمل عدد البيوت المتاح."
        /// VoiceOver: the house on screen, in the list of houses.
        static let shownHouse = "البيت المعروض"
        static let sharingPaused = "مشاركة القراءة متوقّفة في هذا البيت."
        static let enableSharing = "مشاركة تقدّمي مع هذا البيت"
        static let leaving = "توقّفت المشاركة. ستكتمل المغادرة عند الاتصال."
        static let leaveRejected = "توقّفت المشاركة وتعذّرت المغادرة."
        static let retryLeave = "إعادة محاولة المغادرة"

        static let defaultName = "ختمة العائلة"
        static let avatarTitle = "صورتك في البيت"
        static let codePlaceholder = "رمز الدعوة أو رسالتها كاملة"
        static let codeUnreadable = "لم نجد رمز البيت في هذا النص."
        static func formattedCode(_ code: String) -> String {
            code.filter { !$0.isWhitespace && $0 != "-" }.enumerated()
                .map { $0.offset == 4 ? " " + String($0.element) : String($0.element) }.joined()
        }
        static let settings = "إعدادات البيت"
        static let leave = "مغادرة البيت"
        static let leaveConfirm = "مغادرة البيت؟"
        static let leaveBody = "تنتقل أجزاؤك إلى بقية أهل البيت. يلزم الرمز للعودة."
        static let remove = "إزالة من البيت"
        static func removeConfirm(_ name: String) -> String { "إزالة \(name) من البيت؟" }
        static let removeBody = "يتغيّر رمز البيت وتُلغى الدعوات السابقة."
        static let rotateCode = "تغيير رمز البيت"
        static let rotateBody = "يتوقّف الرمز السابق عن العمل."
        static let connectionFailed = "تعذّر الاتصال. يُرجى المحاولة لاحقًا."
        static let takenElsewhere = "أصبح الجزء من نصيب أحد أهل البيت، وحُدّثت الأجزاء."
        static let completed = "تمّت الختمة، الحمد لله."
        static func completedCount(_ n: Int) -> String {
            Common.counted(n, one: "ختمة واحدة مكتملة", two: "ختمتان مكتملتان",
                           plural: "ختمات مكتملة", singular: "ختمة مكتملة")
        }

        // v3 house screen (new: proofread).
        static let familyTitle = "أهل البيت"
        static func completedBefore(_ n: Int) -> String {
            "أتمّ البيت " + Common.counted(n, one: "ختمة", two: "ختمتين", plural: "ختمات", singular: "ختمة") + " من قبل"
        }
        static func nextJuzLine(_ juz: Int) -> String { "جزؤك التالي: \(Copy.Reader.juz(juz))" }
        /// A member's parts: a range when they run on («الأجزاء ٧–١٢»), else a list; then how many are read.
        static func memberParts(_ parts: [Int], read: Int) -> String {
            guard let first = parts.first, let last = parts.last else { return "لا أجزاء بعد" }
            let list: String
            if parts.count == 1 { list = "الجزء \(first.ar)" }
            else if parts.count == 2 { return "الجزءان \(first.ar) و\(last.ar)، قُرئ منهما \(read.ar)" }
            else if last - first + 1 == parts.count { list = "الأجزاء \(first.ar)–\(last.ar)" }
            else { list = "الأجزاء " + parts.map(\.ar).joined(separator: "، ") }
            if parts.count == 1 { return read > 0 ? "\(list)، قُرئ" : list }
            return "\(list)، قُرئ منها \(read.ar)"
        }
        /// The total already describes an empty or fully read assignment. Speak ranges
        /// with «إلى» so they remain clear even when punctuation isn't announced.
        static func readParts(_ completed: [Int], total: Int) -> String {
            guard !completed.isEmpty, completed.count < total else { return "" }
            let parts = completed.sorted()
            // Three or more in a row as a span; one or two as themselves, all joined by «و» so they
            // stay apart when VoiceOver doesn't pause at commas: «١ و٣ ومن ٥ إلى ٨» (r42).
            var runs: [String] = []
            var start = 0
            for end in parts.indices {
                if end + 1 < parts.count && parts[end + 1] == parts[end] + 1 { continue }
                if end - start >= 2 {
                    runs.append("من \(parts[start].ar) إلى \(parts[end].ar)")
                } else {
                    runs.append(contentsOf: parts[start...end].map(\.ar))
                }
                start = end + 1
            }
            return (parts.count == 1 ? "الجزء المقروء: " : "الأجزاء المقروءة: ") + runs.joined(separator: " و")
        }
        /// The same on every phone (r31: excluding only the viewer's day off made two relatives
        /// see different totals). «٢ من ٥» only when everyone has a goal today; when anyone's
        /// is unknown or off (not opened yet, a day off, Shawwal), just how many have finished,
        /// so a gap never reads as falling behind and one early reader is never «١ من ١».
        static func todaySummary(_ circle: ReadingCircle) -> String? {
            let done = circle.doneTodayCount
            guard circle.members.allSatisfy({ $0.todayTarget > 0 }) else {
                return done > 0 ? "إتمام وِرد اليوم: \(Common.people(done))" : nil
            }
            // A noun, not «أتمّ»: the same for everyone.
            return "إتمام وِرد اليوم: \(Home.progress(done, circle.members.count))"
        }
        static func todayStatus(_ member: CircleMember) -> String {
            // Passive and true for both cases a zero covers (not opened yet today; no goal today).
            guard member.todayTarget > 0 else { return "لم يُسجَّل شيء اليوم" }
            return member.isDoneToday ? doneToday : todayProgress(member.todayPages, member.todayTarget)
        }
        static let doneToday = "اكتمل وِرد اليوم"
        static func todayProgress(_ pages: Int, _ target: Int) -> String {
            "اليوم \(pages.ar) من \(Common.pages(target, afterPreposition: true))"
        }
        /// nil name = me.
        // The family tab (owner, 15 Dec 2026: better layout and picture).
        static func juzReadSummary(_ done: Int) -> String { "قُرئ \(juzDone(done))" }
        /// Your own parts, under the khatmah's bar: «أجزاؤك من ٢٦ إلى ٣٠», «جزؤك ٤» or a list.
        static func myParts(_ parts: [Int]) -> String {
            guard let first = parts.first, let last = parts.last else { return "" }
            if parts.count == 1 { return "جزؤك \(first.ar)" }
            if parts.count == 2 { return "جزءاك \(first.ar) و\(last.ar)" }
            if last - first + 1 == parts.count { return "أجزاؤك من \(first.ar) إلى \(last.ar)" }
            return "أجزاؤك " + parts.map(\.ar).joined(separator: "، ")
        }
        static func readJuzN(_ juz: Int) -> String { "\(readJuz) \(juz.ar)" }
        static let familyToday = "أهل البيت اليوم"
        static let details = "التفاصيل"
        static let inviteShort = "دعوة"
        static let codeCopied = "نُسخ الرمز"
        static let copyHint = "نسخ الرمز"
    }

    /// The Home and Lock Screen widgets («الأدوات» in Apple's Arabic). New: the owner proofreads.
    enum Widget {
        static let left = "المتبقّي اليوم"
        static let done = "اكتمل اليوم"
        static let rest = "استراحة اليوم"
        static let nothing = "لا وِرد اليوم"
        static let nextPrayer = "الصلاة القادمة"
        /// Before the app has ever been opened there is nothing to show.
        static let empty = "تبدأ خطتك من التطبيق"
        static let wirdName = "وِرد اليوم"
        static let wirdDescription = "ما بقي من قراءتك اليوم، والبيت يضيء كلما قرأت."
        static let prayersName = "مواقيت الصلاة"
        static let prayersDescription = "الصلوات الخمس في سمائها، والصلاة القادمة."
        /// In Settings: how to put one on the screen, in Apple's own words for each step.
        static let title = "أدوات الشاشة"
        static let hint = "وِردك وصلواتك على الشاشة الرئيسية وشاشة القفل"
        static let homeSteps = ["ضغطة مطوّلة على مكان فارغ من الشاشة الرئيسية",
                                "«تعديل»، ثم «إضافة أداة»",
                                "البحث عن «ختمة البيت» واختيار الأداة"]
        static let homeTitle = "على الشاشة الرئيسية"
        static let lockTitle = "على شاشة القفل"
        static let lockSteps = ["ضغطة مطوّلة على شاشة القفل، ثم «تخصيص»",
                                "الضغط على مساحة الأدوات تحت الساعة",
                                "اختيار «ختمة البيت»"]
    }

    enum Record {
        static let title = "سجلّك"
        /// Under the month's name: what lights a day.
        static let lights = "يضيء كل يوم يكتمل فيه وِردك."
        static let complete = "مكتمل"
        static let paused = "متوقّف مؤقتًا"
        static let incomplete = "لم يكتمل"
        static let future = "يوم قادم"
        static func today(_ state: String) -> String { "اليوم، \(state)" }
        static let longest = "أطول فترة مواظبة"
        static let daysDone = "أيام إتمام الوِرد"
        static let pages = "صفحات قرأتها"
        static let khatmahs = "ختمات"
        static let noKhatmahYet = "لا ختمة بعد"
        static let unlock = "سجلّك الكامل مع بلس"
        static let unlockDetail = "أطول مواظبة والصفحات والختمات"
    }

    enum LastTen {
        static let title = "العشر الأواخر"
        // Owner-supplied wording: Jamiʿ al-Tirmidhi 3513, https://sunnah.com/tirmidhi:3513.
        static let dua = "اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي"
        static let duaSource = "رواه الترمذي — ٣٥١٣"
        static let deedsTitle = "أعمال الليلة"
        static let deedsAfterMaghrib = "تُسجَّل أعمال الليلة بعد المغرب"
        static let oddNight = "ليلة وترية، لعلّها ليلة القدر"
        static let tonight = "الليلة"
        static func deedLong(_ d: NightDeed) -> String {
            switch d {
            case .qiyam: return "قيام الليل"
            case .quran: return "قراءة القرآن"
            case .dua: return "الدعاء"
            case .sadaqah: return "الصدقة"
            }
        }
        static let duaTag = "دعاء الليلة"
        static func deed(_ d: NightDeed) -> String {
            switch d {
            case .qiyam: return "قيام"
            case .quran: return "قرآن"
            case .dua: return "دعاء"
            case .sadaqah: return "صدقة"
            }
        }
        static let reminder = "تذكير بالقيام"
        static let reminderTime = "وقت التذكير"
        static let reminderHint = "في العشر الأواخر، من العشاء إلى ما قبل الفجر بتوقيت مدينة الصلاة."
    }

    enum Shawwal {
        static let sixTitle = "صيام الستّ من شوّال"
        /// The fasts kept, as a plain count: «يومان من ٦» (r36: numbered boxes read as dates).
        /// New: the owner proofreads.
        static func kept(_ n: Int) -> String {
            // All six kept: a word of acceptance, not a count (r38).
            n >= 6 ? "تمّ صيام الستّ، تقبّل الله" : "\(Common.days(n)) من \(6.ar)"
        }
        static let logFast = "تسجيل يوم صيام"
        /// VoiceOver for the quiet «تراجُع» under the count.
        static let undoFast = "إلغاء آخر يوم صيام"
        /// Fasting is not allowed on Eid day itself: the button waits.
        static let fromSecond = "من ٢ شوّال، بعد يوم العيد"
        /// Eid and Shawwal with the Ramadan khatmah unfinished: the sheet's title. New: the owner
        /// proofreads.
        static let finishRamadanTitle = "إكمال ختمة رمضان"
        /// «نحو ٢١ صفحة يوميًا», above «الإكمال حتى ٦ شوّال».
        static func keepPacePerDay(_ perDay: Int) -> String { "نحو \(Common.pages(perDay)) يوميًا" }
        static func keepPace(until: String) -> String { "الإكمال حتى \(until)" }
        /// «الإكمال على مَهَل حتى ٢٥ شوّال», under its own «نحو ٥ صفحات يوميًا»: the same rounds, later.
        static func lighter(until: String) -> String { "الإكمال على مَهَل حتى \(until)" }
    }

    enum Prayer {
        static func name(_ slot: PrayerSlot) -> String {
            switch slot {
            case .fajr: return "الفجر"
            case .dhuhr: return "الظهر"
            case .asr: return "العصر"
            case .maghrib: return "المغرب"
            case .isha: return "العشاء"
            case .taraweeh: return "التراويح"
            case .qiyam: return "القيام"
            }
        }
        static func method(_ m: PrayerMethod) -> String {
            switch m {
            case .ummAlQura: return "أم القرى"
            case .dubai: return "دبي"
            case .kuwait: return "الكويت"
            case .qatar: return "قطر"
            case .egyptian: return "الهيئة المصرية العامة للمساحة"
            case .muslimWorldLeague: return "رابطة العالم الإسلامي"
            case .karachi: return "جامعة العلوم الإسلامية، كراتشي"
            case .northAmerica: return "أمريكا الشمالية (ISNA)"
            case .turkey: return "رئاسة الشؤون الدينية التركية"
            case .singapore: return "سنغافورة"
            case .tehran: return "طهران"
            case .moonsightingCommittee: return "لجنة رؤية الهلال"
            }
        }
    }

    enum Notify {
        static func prayer(_ slot: PrayerSlot) -> String { "حان وقت صلاة \(Prayer.name(slot))" }
        static func prayerWithPages(_ slot: PrayerSlot, pages: Int) -> String {
            "حان وقت صلاة \(Prayer.name(slot))، وبعدها \(Common.pages(pages)) للقراءة"
        }
        /// The button on a prayer's reminder.
        static let logPrayer = "تسجيل الصلاة"
        static let wirdTitle = "وِردك ينتظرك"
        static let wirdBody = "قراءة هادئة قبل النوم، ليكون ختام يومك بالقرآن."
        /// After the last planned prayer reminder (iOS holds only so many): one tap carries them on.
        static let reopenBody = "تستمرّ تذكيرات الصلاة بفتح التطبيق."
    }

    enum Paywall {
        static let title = "ختمة البيت بلس"
        static let subtitle = "المصحف وخطة القراءة والتذكير وبيت العائلة مجانًا دائمًا."
        static func headlineTrial(_ duration: String) -> String { "\(duration) من بلس مجانًا" }
        /// What Plus adds, as three short columns (two lines each).
        static let featureApps = "قفل التطبيقات\nبلا حدود"
        static let featureHouse = "حتى ١٠ بيوت\nلكلٍّ حتى ٣٠ شخصًا"
        static let featureRecord = "سجلّ القراءة\nالكامل"
        /// The yearly plan against twelve months, rounded down.
        static func saving(_ percent: Int) -> String { "توفير \(percent.ar)٪" }
        static let headline = "أدوات تعينك على الثبات"
        static let benefitApps = "قفل عدد غير محدود من التطبيقات"
        static let benefitCircles = "حتى ١٠ بيوت، في كل بيت حتى ٣٠ شخصًا"
        static let benefitStats = "سجلّ القراءة الكامل"
        static let perYearUnit = "/ سنة"
        static let perMonthUnit = "/ شهر"
        static let plusShort = "بلس"
        static let yearly = "سنوي"
        static let monthly = "شهري"
        static let best = "الأوفر"
        static func trialBadge(_ duration: String) -> String { "\(duration) مجانًا" }
        static func trialWeeks(_ n: Int) -> String { Common.counted(n, one: "أسبوع واحد", two: "أسبوعان", plural: "أسابيع", singular: "أسبوع", countedSingular: "أسبوعًا") }
        static func trialMonths(_ n: Int) -> String { Common.counted(n, one: "شهر واحد", two: "شهران", plural: "أشهر", singular: "شهر", countedSingular: "شهرًا") }
        static func trialYears(_ n: Int) -> String { Common.counted(n, one: "سنة واحدة", two: "سنتان", plural: "سنوات", singular: "سنة") }
        static let storeUnavailable = "تعذّر الوصول إلى App Store"
        static let retry = "إعادة المحاولة"
        static let loading = "جارٍ تحميل الأسعار…"
        static let yearlyPeriod = "في السنة"
        static let monthlyPeriod = "في الشهر"
        static let noTrial = "اشتراك بلا تجربة مجانية"
        static func yearlyDetail(_ price: String, trial: String?) -> String {
            trial.map { "\(trialBadge($0))، ثم \(perYear(price))" } ?? perYear(price)
        }
        // The amount, its currency and its period stay together: at large text «ثم ٩٩» ended a
        // line with «ر.س سنويًا» lost under the fade (r32).
        static func perYear(_ price: String) -> String { "\(Common.unbroken(price))\u{00A0}سنويًا" }
        static func perMonth(_ price: String) -> String { "\(Common.unbroken(price))\u{00A0}شهريًا" }
        static func monthlyEquivalent(_ price: String) -> String { "أي \(Common.unbroken(price)) في الشهر" }
        static func ctaTrial(_ duration: String) -> String { "تجربة \(duration) مجانًا" }
        static let ctaBuy = "الاشتراك الآن"
        /// The terms under the button (new wording: proofread). Apple's line is 24 hours before the
        /// renewal, as SPEC and the trial reminder say; «بيوم» was vaguer. Saying that cancelling in
        /// time costs nothing answers the "charged after I cancelled" reviews.
        static func smallPrintTrial(_ price: String, duration: String) -> String {
            "\(duration) مجانًا، ثم \(Common.unbroken(price))\u{00A0}سنويًا، ويتجدّد الاشتراك تلقائيًا حتى يُلغى. لا يُخصم شيء إن أُلغي من إعدادات حساب Apple قبل نهاية التجربة بما لا يقلّ عن ٢٤ ساعة."
        }
        static func smallPrint(_ price: String, period: String) -> String {
            "\(Common.unbroken(price)) \(period)، ويتجدّد الاشتراك تلقائيًا حتى يُلغى. يمكن الإلغاء في أي وقت من إعدادات حساب Apple، قبل التجديد بما لا يقلّ عن ٢٤ ساعة."
        }
        static let restore = "استعادة المشتريات"
        static let nothingToRestore = "لم نجد اشتراكًا سابقًا على حساب Apple هذا."
        /// Under the trial button, when the reminder can arrive.
        static let trialReminderNote = "نذكّرك قبل نهاية التجربة بيومين."
        static let terms = "الشروط"
        static let privacy = "الخصوصية"
        static let cantAfford = "لا أستطيع الدفع الآن"
        static let cantAffordTitle = "بلس مجانًا لك"
        static let cantAffordBody = "إن كان الاشتراك صعبًا الآن، فبلس مجاني على هذا الجوال، بلا دفع ولا موعد انتهاء. لا نسأل عن السبب ولا نطلب إثباتًا."
        static let cantAffordButton = "تفعيل بلس مجانًا"
        static let cantAffordThanks = "تمّ التفعيل. نسأل الله أن ينفع به."
    }

    enum Settings {
        static let title = "الإعدادات"
        static let subtitle = "التطبيق على إيقاع يومك"
        static let wirdHint = "هدفك، وسجلّك، ومتى يبدأ يومك"
        static let prayerHint = "الأوقات، والتذكير، والقراءة بعد الصلاة"
        static let remindersHint = "تنبيه لطيف عند كل صلاة"
        static let splitHint = "صفحات الوِرد موزّعة على الصلوات"
        static let noAdjustment = "بلا تعديل"
        static let manageSubscription = "إدارة الاشتراك"
        static func khatmahCount(_ n: Int) -> String {
            Common.counted(n, one: "ختمة واحدة", two: "ختمتان", plural: "ختمات", singular: "ختمة")
        }
        static func khatmahsUntil(_ n: Int, day: Int, month: String) -> String { "\(khatmahCount(n)) حتى \(day.ar) \(month)" }
        static func warmUpThen(pages: Int, khatmahs n: Int) -> String {
            "\(Common.pages(pages)) يوميًا حتى رمضان، ثم \(khatmahCount(n))"
        }
        static let yourData = "بياناتك"
        /// Says what really goes to the server: the house and today's pages and goal, which the
        /// family sees (r31).
        static let yourDataHint = "سجلّ القراءة والإعدادات على الجوال. بيانات البيت وتقدّم اليوم على الخادم."
        static let deleteData = "حذف بياناتي من الخادم"
        static let deleteDataHint = "الخروج من كل البيوت وحذف الحساب المجهول"
        static let deleteConfirmTitle = "حذف البيانات من الخادم؟"
        static let deleteConfirmBody = "يُحذف اسمك وتقدّمك من كل البيوت، وتعود الأجزاء إلى أهلها، ويُحذف الحساب المجهول. يبقى سجلّ القراءة على جوالك، والحذف نهائي."
        static let deleteConfirm = "حذف"
        static let deleted = "حُذفت البيانات من الخادم."
        /// The server had already ended this phone's session, so it couldn't be asked to delete.
        static let deletedOnPhone = "حُذفت بياناتك من هذا الجهاز. انقطع ارتباطه بالخادم، فقد يبقى اسمك في البيت حتى يزيله صاحبه. للحذف من الخادم يمكن مراسلتنا: hi@solry.me"
        /// Shown when the server did not confirm: nothing was deleted, nothing was forgotten.
        static let deleteFailed = "لم تُحذف البيانات بعد، فقد تعذّر الوصول إلى الخادم. يُرجى المحاولة مرة أخرى عند توفّر الاتصال."
        static let version = "الإصدار"
        static let prayer = "الصلاة"
        static let method = "طريقة الحساب"
        static func automaticMethod(_ name: String) -> String { "حسب المدينة: \(name)" }
        static let automatic = "تلقائية"
        static let asrHanafi = "العصر حسب المذهب الحنفي"
        static let hijriAdjust = "تعديل التاريخ الهجري"
        static let ramadanLength = "مدة رمضان هذا العام"
        static let ramadanLengthHint = "حسب ما يُعلَن في بلدك، وبه يُحدَّد يوم العيد."
        static func ramadanDays(_ n: Int) -> String { n == 29 ? "٢٩ يومًا" : "٣٠ يومًا" }
        static let location = "المدينة"
        static let locationChanged = "تغيّرت المنطقة الزمنية. يمكن تحديث مدينة الصلاة من الإعدادات."
        static let locating = "جارٍ تحديد الموقع…"
        static let reminders = "تذكير بالصلوات"
        static let readingReminders = "تذكير بالوِرد"
        static let readingRemindersHint = "عدد الصفحات مع تذكير الصلاة، وتذكير مسائي إن بقيت صفحات"
        static let trialReminder = "تذكير قبل نهاية التجربة بيومين"
        static let notificationSettings = "السماح بالإشعارات من إعدادات الجهاز"
        static let split = "تقسيم الصفحات على الصلوات"
        static let followSky = "مشهد الرئيسية مع أوقات الصلاة"
        static let followSkyHint = "يصبح المشهد ليليًا بعد المغرب."
        static let wird = "القراءة"
        static let goal = "الهدف"
        /// The goal editor's section of khatmah goals.
        static let goalRamadan = "رمضان"
        static let ramadanReplacesPlan = "تحلّ الخطة الجديدة محلّ الخطة الحالية في أول يوم من رمضان، وتبدأ من الفاتحة."
        static let resetTime = "يبدأ اليوم الجديد"
        static let resetAfterFajr = "بعد الفجر"
        static let resetMidnight = "منتصف الليل"
        static let pauseDays = "أيام الإيقاف المؤقت"
        static let pauseToday = "إيقاف اليوم"
        /// What pausing today really does: no reading due, the lock opens if it is on, and the
        /// streak carries on. Only a khatmah with days still ahead spreads today's pages; on its last
        /// day or after it, the pages simply wait (r36).
        enum PauseEffect { case spreads, waits, rest }
        static func pauseHint(pause: PauseEffect, lock: Bool) -> String {
            var parts: [String]
            switch pause {
            case .spreads: parts = ["تتوزّع صفحات اليوم على الأيام الباقية"]
            case .waits: parts = ["لا وِرد مطلوب اليوم", "وتبقى الصفحات لإكمالها لاحقًا"]
            case .rest: parts = ["لا وِرد مطلوب اليوم"]
            }
            if lock { parts.append("ويُفتح القفل") }
            parts.append("ولا تنقطع مواظبتك")
            return parts.joined(separator: "، ") + "."
        }
        static let lock = "القفل"
        static let subscription = "الاشتراك"
        static let about = "عن التطبيق"
        static let tanzilCredit = "نصّ القرآن: مشروع تنزيل — tanzil.net (رخصة CC BY 3.0). يُعرض كما هو دون أي تعديل."
        static let fontCredit = "خط المصحف: Amiri Quran (رخصة OFL)."
        static let prayerCredit = "أوقات الصلاة: Adhan (رخصة MIT)."
    }

    enum Lock {
        static let shortTitle = "فتح مؤقت"
        static func emergencyLeft(_ n: Int) -> String {
            n == 0 ? "المتبقّي اليوم: لا شيء"
                : "المتبقّي اليوم: " + Common.counted(n, one: "مرة واحدة", two: "مرتان", plural: "مرات", singular: "مرة")
        }
        // The «القفل» tab (new: proofread).
        static let tab = "القفل"
        static let title = "تطبيقاتك بعد وِرد اليوم"
        static let subtitle = "تبقى التطبيقات المختارة مقفلة كل يوم حتى يكتمل وِردك."
        static let accessTitle = "يحتاج القفل إلى إذن من Apple"
        static let accessBody = "يعمل القفل عبر «مدة استخدام الجهاز». تطلب Apple الإذن مرتين، ولا نرى نشاطك في تطبيقاتك."
        static let accessFailed = "لم يكتمل الإذن. يمكنك المحاولة مرة أخرى من هنا."
        static let allow = "متابعة"
        static let lockedTitle = "مقفلة الآن"
        static func lockedBody(_ left: Int) -> String { "المتبقّي: \(Common.pages(left))" }
        static let openTitle = "مفتوحة"
        static let openBody = "اكتمل وِرد اليوم، تقبّل الله."
        static let noReadingBody = "لا وِرد محدّد اليوم، والتطبيقات مفتوحة."
        static let briefTitle = "مفتوحة مؤقتًا"
        static let briefBody = "تُقفل من جديد بعد ٥ دقائق."
        static let offTitle = "القفل متوقّف"
        static let offBody = "بتفعيل القفل تبقى التطبيقات المختارة مقفلة حتى يكتمل وِرد اليوم."
        static let noAccessTitle = "يلزم إذن للقفل"
        static let noAccessBody = "التطبيقات مفتوحة. يمكن متابعة طلب إذن Apple من البطاقة أعلاه."
        static let noAppsTitle = "لم تُختَر تطبيقات"
        static let noAppsBody = "التطبيقات مفتوحة. يبدأ القفل باختيار التطبيقات من البطاقة أدناه."
        static let eidTitle = "مفتوحة في أيام العيد"
        static let eidBody = "عيدكم مبارك. يعود القفل بعد العيد، والقراءة تُحتسب كالمعتاد."
        static let pausedTitle = "القفل متوقّف اليوم"
        static let pausedBody = "التطبيقات مفتوحة اليوم، ويعود القفل مع يوم القراءة الجديد."
        /// Resuming brings back today's pages as well as the lock, so it says both (r31).
        static let resumeToday = "استئناف الوِرد والقفل"
        static let prayerTitle = "مقفلة لوقفة الصلاة"
        static let prayerBody = "تبقى التطبيقات مقفلة حتى نهاية الوقفة، ولو اكتمل وِرد اليوم."
        static let selectionTooLarge = "الحدّ المجاني ٣ اختيارات. يمكن تقليل العدد أو المتابعة دون القفل."
        static let selectionEmpty = "لم تُختَر تطبيقات بعد. يمكن إعادة المحاولة أو المتابعة دون القفل."
        static let appsTitle = "التطبيقات المختارة"
        static let callsNote = "المكالمات لا تُقفل أبدًا."
        static func chosen(_ n: Int) -> String { "المحدّد: \(n.ar)" }
        static let chooseApps = "اختيار التطبيقات"
        static let changeApps = "تعديل الاختيار"
        static func freeLimit(_ n: Int) -> String { "يمكن قفل حتى \(Common.counted(n, one: "تطبيق واحد", two: "تطبيقين", plural: "تطبيقات", singular: "تطبيق", countedSingular: "تطبيقًا")) مجانًا، ومع بلس بلا حدّ." }
        static let shortButton = "فتح لمدة ٥ دقائق"
        static let enableTitle = "قفل التطبيقات"
        static let enableBody = "تبقى مقفلة حتى يكتمل وِرد اليوم."
        static let turnOn = "تفعيل القفل"
        static let resetTitle = "يبدأ القفل كل يوم"
        static let resetBody = "مع بداية يوم القراءة الجديد."
        static let privacy = "قائمة التطبيقات تبقى على جوالك ولا تصلنا."
        // Onboarding step.
        static let stepTitle = "تطبيقاتك تنتظر إتمام وِردك"
        static let stepSubtitle = "تبقى تطبيقاتك المُلهية المختارة مقفلة كل يوم حتى يكتمل وِردك."
        static let stepPoints = ["التطبيقات المختارة فقط", "المكالمات لا تُقفل أبدًا", "فتح مؤقت لمدة ٥ دقائق عند الحاجة", "اختيار التطبيقات يبقى على جوالك"]
        static let stepNote = "تطلب Apple الإذن مرتين، ثم يأتي اختيار التطبيقات."
        static let stepPrimary = "تفعيل القفل"
    }
}

// MARK: Onboarding v2 (after studying Sukoon's flow; see design/research/sukoon-onboarding.md)

extension Copy.Common {
    static func hours(_ n: Int, oblique: Bool = false) -> String {
        counted(n, one: "ساعة واحدة", two: oblique ? "ساعتين" : "ساعتان", plural: "ساعات", singular: "ساعة")
    }
    static func minutes(_ n: Int, oblique: Bool = false) -> String {
        counted(n, one: "دقيقة واحدة", two: oblique ? "دقيقتين" : "دقيقتان", plural: "دقائق", singular: "دقيقة")
    }
    /// Follows «بعد» in the prayer strip. Full units wrap in its flexible section header.
    static func countdown(hours h: Int, minutes m: Int) -> String {
        let minutes = counted(m, one: "دقيقة", two: "دقيقتين", plural: "دقائق", singular: "دقيقة")
        guard h > 0 else { return minutes }
        let hours = counted(h, one: "ساعة", two: "ساعتين", plural: "ساعات", singular: "ساعة")
        return m == 0 ? hours : "\(hours) و\(minutes)"
    }
    static let back = "رجوع"
    static let search = "بحث"
    static let clear = "مسح"
}

extension Copy.Onboarding {
    static let haveCode = "عندي رمز دعوة من أهلي"

    static let whoTitle = "لمن هذه الخطة؟"
    static let whoSubtitle = "نُعِدّ لك خطة مناسبة، ويمكنك تغييرها لاحقًا."
    static let whoMe = "لي"
    static let whoMeLine = "وِردي اليومي وختمتي"
    static let whoMeBody = "خطة تناسب وقتك، وتذكير لطيف بعد كل صلاة."
    static let whoFamily = "لي ولأهلي"
    /// «ختمة البيت» is the app's name; the house's khatmah is «الختمة المشتركة» everywhere (r31).
    static let whoFamilyLine = "ختمة مشتركة"
    // Not "a window lights up with each part": the window wall was retired (the majlis shows the circle).
    static let whoFamilyBody = "نوزّع الأجزاء الثلاثين بينكم، وتكتمل الختمة بقراءة الجميع."

    static let nameTitle = "بماذا نناديك؟"
    static let nameSubtitle = "الاسم الأول يكفي."
    static let namePlaceholder = "اسمك"
    static let avatarLabel = "صورتك في البيت"
    static let namePrivacy = "يبقى اسمك على جوالك، ولا يراه إلا أهل البيت عند الانضمام إليه."

    static let hopeTitle = "ما الأقرب إلى قلبك؟"
    static let hopeSubtitle = "نبني خطتك عليه."
    /// No «نختم معًا في البيت»: the step before (لي / لي ولأهلي) already asks it, and a "just me"
    /// answer here made no house.
    static let hopes: [(id: String, title: String)] = [
        ("ramadan", "أختم القرآن في رمضان"),
        ("steady", "وِرد ثابت لا ينقطع"),
        ("return", "أعود إلى القرآن بعد انقطاع"),
    ]

    static let obstaclesTitle = "وما الذي يقف في الطريق؟"
    static let obstaclesSubtitle = "يمكن اختيار أكثر من عائق."
    static let obstacles: [(id: String, title: String)] = [
        ("fade", "أبدأ بحماس ثم أتوقّف"),
        ("behind", "يفوتني يوم فأستسلم"),
        ("forget", "أنسى وسط زحمة اليوم"),
        ("phone", "الجوال يأخذ وقتي"),
        ("unsure", "لا أعرف كم أقرأ كل يوم"),
    ]
    static let thatsMe = "نعم، ينطبق عليّ"

    static let phoneTitle = "كم ساعة يبقى الجوال في يدك يوميًا؟"
    static let phoneSubtitle = "يكفي رقم تقريبي."
    static let phoneUnit = "يوميًا"
    /// Beside the big number on the phone step: «ساعات يوميًا» for 3 to 10, «ساعة يوميًا» for 1
    /// and 2 (a dual after a numeral, «٢ ساعتان», would say the two twice).
    static func phoneHoursUnit(_ h: Int) -> String { "\((3...10).contains(h) ? "ساعات" : "ساعة") \(phoneUnit)" }
    static func phoneReaction(_ h: Int) -> String {
        switch h {
        case ...2: return "أقلّ من معظم الناس، ما شاء الله."
        case 3...5: return "استخدامك قريب من المتوسط، والساعات تتراكم دون أن نشعر."
        default: return "كثير منّا كذلك. لنخصّص بعض الوقت للقرآن."
        }
    }

    static let costTitle = "وقتك، بالأرقام"
    static let costSubtitle = "حسبناه من جوابك."
    static let costWeek = "كل أسبوع"
    /// "in N days" with the genitive dual: في يوم واحد / في يومين / في ٥ أيام.
    static func inDays(_ days: Int) -> String {
        switch days {
        case 1: return "يوم واحد"
        case 2: return "يومين"
        default: return Copy.Common.days(days)
        }
    }
    static func costKhatm(_ days: Int) -> String { "هذا الوقت يكفي لختم القرآن كاملًا في نحو \(inDays(days))، بقراءة متأنية." }
    /// Neutral at any hour count: «١٨٪ فقط» became «٧٠٪ فقط» at one hour, right after the phone
    /// step praised a light user (r29).
    static func costRamadan(_ minutes: Int, hours: Int) -> String {
        "وختمة رمضان تحتاج نحو \(Copy.Common.minutes(minutes, oblique: true)) يوميًا، من أصل \(Copy.Common.hours(hours, oblique: true)) يوميًا على الجوال."
    }
    static let costNote = "بحساب دقيقتين للصفحة تقريبًا."
    static let costHope = "وهذا ما سنفعله معًا."
    static let costShare = "مشاركة"
    static func costShareText(_ h: Int, _ days: Int) -> String {
        "وقتي على الجوال: \(Copy.Common.hours(h)) يوميًا. بهذا الوقت يمكنني ختم القرآن في \(inDays(days)). أجرّب «ختمة البيت» في رمضان."
    }
    static let showMeHow = "لنرَ كيف"

    static func changesTitle(_ name: String) -> String { name.isEmpty ? "هذا ما سيتغيّر معنا" : "\(name)، هذا ما سيتغيّر معنا" }
    static let changesSubtitle = "وهذا ما يعين على كل ما اخترته."
    static let benefits: [String: (icon: String, title: String, body: String)] = [
        "fade": ("square.stack.3d.up.fill", "قليل يتكرّر", "صفحات قليلة بعد كل صلاة، لا جلسة طويلة تُثقلك."),
        "behind": ("arrow.triangle.2.circlepath", "إن فاتك يوم، فلا لوم", "نوزّع ما فاتك على الأيام الباقية بهدوء، أو نؤجّل الختمة أسبوعًا."),
        "forget": ("bell.badge.fill", "تذكير في وقته", "بعد الأذان بدقائق، ومعه عدد الصفحات المطلوبة."),
        "phone": ("book.fill", "وقت للقرآن وسط اليوم", "صفحات قليلة بعد الصلوات، وتذكير بالقرآن وسط انشغالك بالجوال."),
        "unsure": ("list.number", "خطة واضحة كل يوم", "صفحات اليوم، وما بقي لختمتك."),
        "family": ("house.fill", "بيت العائلة", "لكلٍّ منكم نصيبه، والختمة تكتمل بكم."),
    ]
    /// This promise is shown only while the Screen Time lock is available.
    static let phoneBenefitWithLock = (icon: "lock.fill", title: "القرآن أولًا", body: "تبقى تطبيقاتك المُلهية مقفلة حتى يكتمل وِردك، ليبدأ يومك بالقرآن.")

    static let planWhenTitle = "أوقات القراءة"
    static let planRamadanNote = "حتى رمضان: ٥ صفحات يوميًا للتهيئة، ثم تبدأ الختمة من الفاتحة في أول يوم من رمضان."
    static let planWhenSubtitle = "يمكن اختيار صلوات للقراءة بعدها، وسنوزّع الصفحات عليها."
    static let planPickOne = "اختيار صلاة واحدة على الأقل."

    static let tryTitle = "تجربة سريعة"
    static let trySubtitle = "سورة العصر آيةً آيةً. بعد قراءة كل آية، يمكن سحبها إلى أيّ جانب أو الضغط على «قرأتُها»."
    static let tryWait = "يُتاح «التالي» بعد قراءة السورة"
    static let tryDone = "هكذا كل يوم: تتمّ القراءة، فيُفتح الباب."

    static let notifyNoAds = "لا نرسل عروضًا أو إعلانات، ولا نستخدم بياناتك لتتبّعك."
    /// The times on the two sample notifications, as iOS shows them.
    static let notifyPreviewNow = "الآن"
    static let notifyPreviewEvening = "٩:٣٠ م"

    static func building(_ name: String) -> String { name.isEmpty ? "نجهّز خطتك…" : "نجهّز خطة \(name)…" }
    static func buildingPrayerTimes(_ city: String) -> String { "أوقات الصلاة في \(city)" }
    static func buildingSplit(_ pages: Int) -> String { "توزيع \(Copy.Common.pages(pages, afterPreposition: true)) على الصلوات" }
    static let buildingReminders = "تذكير بعد كل صلاة"
    static func readyTitle(_ name: String) -> String { name.isEmpty ? "خطتك جاهزة" : "خطة \(name) جاهزة" }
    static let readySubtitle = "بداية هادئة، والخطة قابلة للتغيير متى شئت."
    static let readyFamily = "بعد هذه الخطوات: إنشاء بيت العائلة ودعوة الأهل إليه."
    static let readyJoin = "تمّ الانضمام إلى بيت الأهل."
    static let readyGo = "ممتاز"
}

extension Copy.Notify {
    static let trialTitle = "بقي يومان على نهاية تجربة بلس"
    static let trialBody = "لإيقاف التجديد، يمكن إلغاء الاشتراك من إعدادات حساب Apple قبل نهاية التجربة بما لا يقلّ عن ٢٤ ساعة."
}
