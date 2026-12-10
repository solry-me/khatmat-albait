import Foundation
import WirdCore

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ كل نصوص التطبيق في ملف واحد — للمراجعة اللغوية بسهولة.                    │
// │ All app text lives here so Hamza can proofread it in one place.          │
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
        static let skip = "تخطّي"
        static let done = "تم"
        static let cancel = "إلغاء"
        static let close = "إغلاق"
        static let save = "حفظ"
        static let edit = "تعديل"
        static func pages(_ n: Int) -> String {
            switch n {
            case 1: return "صفحة واحدة"
            case 2: return "صفحتان"
            case 3...10: return "\(n.ar) صفحات"
            default: return "\(n.ar) صفحة"
            }
        }
        static func days(_ n: Int) -> String {
            switch n {
            case 1: return "يوم واحد"
            case 2: return "يومان"
            case 3...10: return "\(n.ar) أيام"
            default: return "\(n.ar) يومًا"
            }
        }
        static func people(_ n: Int) -> String {
            switch n {
            case 1: return "شخص واحد"
            case 2: return "شخصان"
            case 3...10: return "\(n.ar) أشخاص"
            default: return "\(n.ar) شخصًا"
            }
        }
    }

    enum Onboarding {
        static let welcomeTitle = "القرآن أولًا،\nوجوالك بعد وِردك"
        /// Until the lock ships, the welcome promises only what the app does.
        static let welcomeTitleNoLock = "قرآنك كل يوم،\nبعد كل صلاة"
        static let welcomeBody = "تطبيقاتك المشتّتة تنتظر حتى تُنهي وِردك اليومي. بعدها يعود جوالك كما كان."
        static let welcomeBodyNoLock = "صفحات قليلة بعد كل صلاة، وتذكير لطيف، وختمة تجمع أهل البيت."
        static let welcomeFree = "المصحف والتذكير والحلقة مجانية. وبلس اشتراك اختياري للأدوات."

        static let goalTitle = "ما هدفك؟"
        static let goalSubtitle = "يمكنك تغييره في أي وقت."
        static let goalOneKhatmah = "ختمة واحدة في رمضان"
        static let goalTwoKhatmahs = "ختمتان"
        static let goalThreeKhatmahs = "ثلاث ختمات"
        static let goalDaily = "وِرد يومي ثابت"
        static let goalDailyHint = "عدد الصفحات يوميًا"
        static func khatmahsBy(_ n: Int) -> String {
            switch n { case 1: return goalOneKhatmah; case 2: return goalTwoKhatmahs; default: return goalThreeKhatmahs }
        }

        static let planTitle = "خطتك"
        static func planLine(_ pages: Int) -> String { "\(Common.pages(pages)) يوميًا" }
        static func planSplit(_ perPrayer: Int) -> String { "أي \(Common.pages(perPrayer)) بعد كل صلاة" }
        static func planSplitUneven(_ min: Int, _ max: Int) -> String { "أي \(min.ar)–\(max.ar) صفحات بعد كل صلاة" }
        static let planReassure = "إن فاتك يوم، نوزّع الباقي على الأيام القادمة بهدوء."

        static let appsTitle = "التطبيقات التي تُشغلك"
        static let appsNote = "المكالمات لا تُقفل أبدًا. ويمكنك الفتح المؤقت في أي وقت."

        static let locationTitle = "أين تصلّي؟"
        static let locationBody = "لنحسب أوقات الصلاة ونقسّم صفحاتك عليها."
        static let useMyLocation = "تحديد موقعي"
        static let pickCity = "اختيار المدينة"

        static let notifyTitle = "تذكير لطيف"
        static let notifyBody = "نذكّرك بالصلاة وبقراءتك، بلطف وبلا إزعاج."
        static let plusTitle = "مجاني، ومعه بلس إن أردت"
        static let plusFreeHeader = "مجاني دائمًا"
        static let plusFree = ["المصحف كاملًا", "خطة القراءة", "أوقات الصلاة والتذكير", "حلقة حتى ٥ أشخاص", "العشر الأواخر وشوال"]
        static let plusPaidHeader = "بلس"
        static let startFree = "البدء بالمجاني"
        static let notifyAllow = "تفعيل التذكير"
    }

    enum Home {
        static let title = "اليوم"
        /// Tab bar label (the owner's tab names: home, lock, family).
        static let tab = "الرئيسية"
        static let continueReading = "متابعة القراءة"
        static let startReading = "ابدأ قراءة اليوم"
        static let readMore = "المزيد من القراءة"
        static func progress(_ read: Int, _ target: Int) -> String { "\(read.ar) / \(target.ar)" }
        static let wirdLabel = "قراءة اليوم"
        static func catchUpTitle(_ perDay: Int, _ daysLeft: Int) -> String {
            "وزّعنا ما فات على ما بقي: \(Common.pages(perDay)) يوميًا، وباقي \(Common.days(daysLeft))."
        }
        static func catchUpLighter(_ perDay: Int) -> String { "خفّفها: أكمل بعد أسبوع (\(Common.pages(perDay)) يوميًا)" }
        static func pagesLeft(_ n: Int) -> String { "باقي \(Common.pages(n))" }
        static let wirdDone = "تمّت قراءة اليوم"
        static let accepted = "تقبّل الله"
        static func pagesToday(_ n: Int) -> String { "\(Common.pages(n)) اليوم" }
        static func streak(_ n: Int) -> String {
            switch n {
            case 0: return startToday
            case 1: return "يوم واحد"
            case 2: return "يومان متتاليان"
            case 3...10: return "\(n.ar) أيام متتالية"
            default: return "\(n.ar) يومًا متتاليًا"
            }
        }
        static let startToday = "ابدأ اليوم"
        static func circleSummary(_ done: Int, _ total: Int) -> String { "\(done.ar) من \(total.ar) أتمّوا قراءة اليوم" }
        static func afterPrayer(_ name: String) -> String { "بعد \(name)" }
        static let prayersTitle = "صلوات اليوم"
        static let afterEachPrayer = "بعد كل صلاة"
        static let unlockedNote = "تطبيقاتك مفتوحة الآن"
        static let lockedNote = "تطبيقاتك تنتظر قراءتك"
        static let andAppsOpen = " وتُفتح تطبيقاتك"
    }

    /// «وقفة للصلاة»: the pray button, the pause's length, the pause itself, and its end.
    /// New: Hamza proofreads.
    enum Pause {
        static let title = "وقفة للصلاة"
        static func subtitle(_ slot: PrayerSlot?) -> String {
            slot.map { "صلاة \(Prayer.name($0))، بلا عجلة" } ?? "صلاة بلا عجلة"
        }
        /// The big button on Home.
        static func button(_ slot: PrayerSlot?) -> String {
            slot.map { "وقفة لصلاة \(Prayer.name($0))" } ?? title
        }
        static let running = "وقفتك مستمرة"
        static let howLong = "كم تطول الوقفة؟"
        static let howLongLocks = "تبقى تطبيقاتك مقفلة طوالها"
        static let howLongCalm = "وقت يكفي لوضوء وصلاة بهدوء"
        static func minutes(_ n: Int) -> String {
            switch n {
            case 1: return "دقيقة واحدة"
            case 2: return "دقيقتان"
            case 3...10: return "\(n.ar) دقائق"
            default: return "\(n.ar) دقيقة"
            }
        }
        static let minuteUnit = "دقيقة"
        static func apps(_ n: Int) -> String {
            switch n {
            case 1: return "تطبيق واحد"
            case 2: return "تطبيقان"
            case 3...10: return "\(n.ar) تطبيقات"
            default: return "\(n.ar) تطبيقًا"
            }
        }
        static func locksNote(_ n: Int) -> String { "يُقفل \(apps(n)) أثناء صلاتك" }
        static let noLockNote = "القفل غير مفعّل، فتبقى التطبيقات مفتوحة أثناء الوقفة"
        static let begin = "بدء الوقفة"
        static let shortest = "أقصر وقفة ١٥ دقيقة، حتى يعيد iOS فتح التطبيقات في وقتها."
        static let activeTitle = "وقفتك"
        static let untilEnd = "حتى تنتهي الوقفة"
        static let steps = ["هدوء", "وضوء", "صلاة"]
        static func locked(_ n: Int) -> String { "التطبيقات المقفلة: \(n.ar)" }
        static let finish = "أنهيتُ صلاتي"
        static func logged(_ slot: PrayerSlot?) -> String {
            slot.map { "سُجّلت صلاة \(Prayer.name($0))" } ?? "انتهت الوقفة"
        }
        static let appsOpen = "عادت تطبيقاتك"
    }

    enum Season {
        static func ramadanDay(_ day: Int, _ length: Int) -> String { "رمضان — اليوم \(day.ar) من \(length.ar)" }
        /// Days of Ramadan left after today (the date line already says which day it is).
        static func ramadanLeft(_ n: Int) -> String {
            switch n {
            case 0: return "آخر يوم من رمضان"
            case 1: return "باقي يوم واحد من رمضان"
            case 2: return "باقي يومان من رمضان"
            case 3...10: return "باقي \(n.ar) أيام من رمضان"
            default: return "باقي \(n.ar) يومًا من رمضان"
            }
        }
        static let lastTen = "العشر الأواخر"
        static let maybeQadr = "لعلّها ليلة القدر"
        static func night(_ n: Int) -> String { "ليلة \(n.ar)" }
        static func preRamadan(_ days: Int) -> String { days == 1 ? "رمضان غدًا" : "رمضان بعد \(Common.days(days))" }
        static let preRamadanBody = "عادة صغيرة من الآن، ليأتي رمضان والقلب مستعد."
        static func eid(_ day: Int) -> String { "عيدكم مبارك" }
        static let eidBody = "تقبّل الله منا ومنكم"
        static let shawwal = "شوال"
    }

    enum Reader {
        static let tab = "المصحف"
        static func page(_ n: Int) -> String { "صفحة \(n.ar)" }
        static func juz(_ n: Int) -> String { "الجزء \(n.ar)" }
        static func sura(_ name: String) -> String { "سورة \(name)" }
        static let markRead = "قرأتُ هذه الصفحة"
        static let marked = "قُرئت"
        static let doneTitle = "تمّت قراءة اليوم — تقبّل الله"
        static let doneUnlocked = "تطبيقاتك مفتوحة الآن."
        static let keepReading = "متابعة القراءة"
        static let backHome = "العودة"
        static let khatmahDone = "تمّت الختمة — تقبّل الله"
        static let khatmahBody = "ما أجمل أن تبدأ ختمة جديدة."
        static let fontSize = "حجم الخط"
        static let theme = "المظهر"
        static let themeAuto = "تلقائي"
        static let themePaper = "ورقي"
        static let themeNight = "ليلي"
        static let source = "نص المصحف من مشروع تنزيل (tanzil.net) — برواية حفص عن عاصم، الرسم العثماني."
        static func todayCounter(_ read: Int, _ target: Int) -> String { "\(read.ar) من \(target.ar)" }
        // Verse cards (new: proofread).
        static let suraIndex = "فهرس السور"
        static func suraProgress(_ read: Int, _ total: Int) -> String { "\(read.ar) من \(total.ar) آية" }
        static let suraDone = "تمّت السورة"
        static let swipeHint = "سحبة على الآية تجعلها مقروءة"
        static let markVerse = "قرأتها"
        static let unmarkVerse = "تراجع"
        static let nextSura = "السورة التالية"
        static func ayas(_ n: Int) -> String { "\(n.ar) آية" }
        static let layout = "طريقة العرض"
        static let layoutVerses = "آية آية"
        static let layoutPages = "صفحات المصحف"
        static let settings = "إعدادات القراءة"
        static func todayPages(_ read: Int, _ target: Int) -> String { "اليوم \(read.ar) من \(target.ar) صفحة" }
        static let readTitle = "الآيات المقروءة"
        static let readHint = "سحبة على الآية تعيدها إلى القراءة."
    }

    enum Circle {
        static let title = "حلقتي"
        /// Tab bar label and the Home section that leads to it.
        static let tab = "العائلة"
        static let invite = "دعوة الأهل والأصحاب"
        static func inviteMessage(code: String, link: String) -> String {
            "انضمّ لبيتنا في «ختمة البيت»، نختم القرآن معًا هذا رمضان 🤍 الرمز: \(code) — \(link)"
        }
        static let khatmahTitle = "الختمة المشتركة"
        static func juzDone(_ done: Int) -> String { "\(done.ar) من ٣٠ جزءًا" }
        static let todayTitle = "قراءة اليوم"
        static let createTitle = "حلقة جديدة"
        static let createBody = "حلقة صغيرة مع الأهل أو الأصحاب. نوزّع الأجزاء الثلاثين بينكم، والكل يرى تقدّم الجميع."
        static let createButton = "إنشاء الحلقة"
        static let joinButton = "عندي رمز"
        static let joinAction = "انضمام"
        static let namePlaceholder = "اسم الحلقة (مثلًا: عائلة أبو خالد)"
        static let yourName = "اسمك كما يراه أهلك"
        static let dedicationPlaceholder = "إهداء الختمة (اختياري)، مثلًا: لروح الوالد رحمه الله"
        static let shareCard = "مشاركة بطاقة الحلقة"
        static let cardFooter = "حمّل «ختمة البيت» وانضم بالرمز"
        static let codeLabel = "رمز الحلقة"
        static let you = "أنت"
        static let redistribute = "إعادة توزيع الأجزاء"
        static let joinSoon = "الانضمام بالرمز يحتاج اتصالًا بالخادم، وسيعمل قريبًا."
        static let joinFailed = "لم نجد حلقة بهذا الرمز، أو اكتمل عددها. تأكد من الرمز وحاول مرة أخرى."
        static let offline = "تعذّر الاتصال الآن. التغييرات محفوظة وستُرسل لاحقًا."
        static func members(_ n: Int, _ limit: Int) -> String { "\(n.ar) من \(limit.ar)" }
        static let nextJuz = "جزؤك التالي"
        static let readJuz = "اقرأ الجزء"
        static let markJuzRead = "قرأته"
        static let undo = "تراجع"
        static let release = "اتركه لغيري"
        static let take = "أتولّى هذا الجزء"
        static let takeNote = "يصير الجزء عندك، ويبقى الأجر للجميع."
        static let yours = "جزؤك"
        static func with(_ name: String) -> String { "مع \(name)" }
        static func pageRange(_ from: Int, _ to: Int) -> String { "من صفحة \(from.ar) إلى \(to.ar)" }
        static let legendRead = "مقروء"
        static let legendMine = "أجزاؤك"
        static let legendOthers = "عند الأهل"
        static let legendFree = "متاح لمن يريده"
        static let allMineDone = "أتممت أجزاءك، ما شاء الله"
        static let helpBody = "بقيت أجزاء عند الأهل. تساعد بجزء؟"
        static let helpButton = "أساعد"
        static let khatmahAlmost = "الختمة تكتمل بكم."
        static let privacy = "يرى أهل البيت الأجزاء وإنجاز قراءة اليوم فقط. صلاتك وأيام الإيقاف تبقى لك."

        // v3 house screen (new: proofread).
        static let familyTitle = "أهل البيت"
        /// nil name = me.
        static func memberJuz(_ name: String?, _ done: Int, _ total: Int) -> String {
            guard let name else { return "أجزاؤك: \(done.ar) من \(total.ar) مقروءة" }
            return "أجزاء \(name): \(done.ar) من \(total.ar) مقروءة"
        }
        static let tapMemberHint = "بلمسة على صورة أي فرد تظهر نوافذه في البيت"
        static let codeCopied = "نُسخ الرمز"
        static let copyHint = "نسخ الرمز"
    }

    enum Record {
        static let title = "سجلّك"
        /// Beside the streak's number (in the star).
        static func streakWords(_ n: Int) -> String {
            switch n {
            case 0: return Home.startToday
            case 1: return "يوم"
            case 2: return "يومان متتاليان"
            case 3...10: return "أيام متتالية"
            default: return "يومًا متتاليًا"
            }
        }
        static let lights = "يضيء في الشهر كل يوم تتمّ فيه القراءة."
        static func doneIn(_ n: Int) -> String { "تمّت في \(Common.days(n))" }
        static let legendDone = "تمّت"
        static let legendMissed = "فاتت"
        static let legendToday = "اليوم"
        static let longest = "أطول سلسلة"
        static let daysDone = "أيام تمّت فيها القراءة"
        static let pages = "صفحات قرأتها"
        static let khatmahs = "ختمات"
        static let unlock = "سجلّك كاملًا مع بلس"
        static let unlockDetail = "أطول سلسلة، الصفحات، الختمات"
    }

    enum LastTen {
        static let title = "العشر الأواخر"
        // ⚠️ VERIFY (Hamza/dad): copy the du'a and its wording word for word from the source
        // before release. Narrations differ slightly (e.g. «عفوٌّ كريم» in some prints of
        // al-Tirmidhi). AI must not write or "fix" this text.
        static let dua = "اللهم إنك عفوٌّ تحب العفو فاعفُ عني"
        static let duaSource = "رواه الترمذي"
        static let deedsTitle = "أعمال الليلة"
        /// Under tonight's number: what the lanterns mean.
        static let lanternsNote = "فانوس كل ليلة يضيء بأعمالها."
        static let duaTag = "دعاء الليلة"
        static func deed(_ d: NightDeed) -> String {
            switch d {
            case .qiyam: return "قيام"
            case .quran: return "قرآن"
            case .dua: return "دعاء"
            case .sadaqah: return "صدقة"
            }
        }
        static let reminder = "تذكير القيام"
    }

    enum Shawwal {
        static let sixTitle = "صيام الست من شوال"
        static let continueTitle = "واصل بعد رمضان"
        static let continueBody = "وِرد أخف يحفظ العادة: ٥ صفحات يوميًا، أي صفحة بعد كل صلاة."
        static let continueButton = "اجعل وِردي ٥ صفحات"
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
            "حان وقت صلاة \(Prayer.name(slot)) · اقرأ بعدها \(Common.pages(pages))"
        }
        static let wirdTitle = "صفحاتك تنتظرك"
        static let wirdBody = "بضع صفحات قبل النوم، وتختم يومك بالقرآن."
    }

    enum Paywall {
        static let title = "ختمة البيت بلس"
        static let subtitle = "القرآن والأذكار مجانية دائمًا. بلس أدواتٌ تعينك على الثبات."
        static let benefitApps = "قفل عدد غير محدود من التطبيقات"
        static let benefitCircles = "حلقات أكبر — حتى ٣٠ شخصًا"
        static let benefitStats = "سجلّ قراءتك كاملًا: أطول سلسلة، الصفحات، الختمات"
        static let alwaysFree = "المصحف وخطة القراءة والتذكير وبيت العائلة ومواسم رمضان مجانية دائمًا."
        static let comingSoon = "وقريبًا لمشتركي بلس: قفل التطبيقات حتى تُتمّ قراءة اليوم."
        static let plusShort = "بلس"
        static let benefitSchedules = "جداول قفل مخصّصة"
        static let yearly = "سنوي"
        static let monthly = "شهري"
        static let best = "الأوفر"
        static let trialBadge = "٣ أيام مجانًا"
        static func perYear(_ price: String) -> String { "\(price) سنويًا" }
        static func perMonth(_ price: String) -> String { "\(price) شهريًا" }
        static func monthlyEquivalent(_ price: String) -> String { "أي \(price) في الشهر" }
        static let ctaTrial = "تجربة ٣ أيام مجانًا"
        static let ctaBuy = "الاشتراك الآن"
        static func smallPrintTrial(_ price: String) -> String {
            "تجربة مجانية ٣ أيام، ثم \(price) سنويًا، ويتجدد الاشتراك تلقائيًا. يمكنك الإلغاء في أي وقت من إعدادات Apple، قبل انتهاء التجربة بـ ٢٤ ساعة على الأقل."
        }
        static func smallPrint(_ price: String, period: String) -> String {
            "\(price) \(period)، ويتجدد الاشتراك تلقائيًا ما لم تُلغِه قبل نهاية المدة بـ ٢٤ ساعة على الأقل. يمكنك الإلغاء في أي وقت من إعدادات Apple."
        }
        static let restore = "استعادة المشتريات"
        static let terms = "الشروط"
        static let privacy = "الخصوصية"
        static let cantAfford = "الاشتراك صعب عليك الآن؟ بلس مجانًا لك"
        static let cantAffordTitle = "بلس مجانًا لك"
        static let cantAffordBody = "إن كان الاشتراك صعبًا عليك الآن، فهو لك مجانًا. لا نسأل عن السبب ولا نطلب إثباتًا."
        static let cantAffordButton = "تفعيل بلس مجانًا"
        static let cantAffordThanks = "تم التفعيل. نسأل الله أن ينفعك به."
        static let active = "بلس مفعّل — جزاك الله خيرًا"
    }

    enum Settings {
        static let title = "الإعدادات"
        static let subtitle = "اجعل التطبيق على إيقاع يومك"
        static let wirdHint = "هدفك، وسجلّك، ومتى يبدأ يومك"
        static let prayerHint = "الأوقات، والتذكير، والقراءة بعد الصلاة"
        static let remindersHint = "تنبيه لطيف عند كل صلاة"
        static let splitHint = "صفحات اليوم موزّعة بعد الصلوات"
        static let noAdjustment = "بلا تعديل"
        static let manageSubscription = "إدارة الاشتراك"
        static let plusRow = "ما يضيفه الاشتراك"
        static let version = "الإصدار"
        static let prayer = "الصلاة"
        static let method = "طريقة الحساب"
        static let automatic = "تلقائي"
        static let asrHanafi = "العصر بالمذهب الحنفي"
        static let hijriAdjust = "تعديل التاريخ الهجري"
        static let location = "المدينة"
        static let reminders = "تذكير الصلوات"
        static let split = "تقسيم الصفحات على الصلوات"
        static let followSky = "«اليوم» يتبع وقت النهار"
        static let followSkyHint = "الفجر والعصر والمغرب والليل: يتغيّر المشهد مع الوقت، ويصير داكنًا بعد المغرب."
        static let wird = "القراءة"
        static let goal = "الهدف"
        static let resetTime = "يبدأ اليوم الجديد"
        static let resetAfterFajr = "بعد الفجر"
        static let resetMidnight = "منتصف الليل"
        static let pauseDays = "أيام إيقاف مؤقت"
        static let pauseToday = "إيقاف اليوم"
        static let pauseHint = "لا يُحسب اليوم الموقوف ولا ينقطع تتابعك."
        static let lock = "القفل"
        static let subscription = "الاشتراك"
        static let about = "عن التطبيق"
        static let tanzilCredit = "نص القرآن: مشروع تنزيل — tanzil.net (رخصة CC BY 3.0). يُعرض كما هو دون أي تعديل."
        static let fontCredit = "خط المصحف: Amiri Quran (رخصة OFL)."
        static let prayerCredit = "أوقات الصلاة: Adhan (رخصة MIT)."
    }

    enum Lock {
        static let shieldTitle = "ختمة البيت"
        static func shieldTitle(_ left: Int) -> String { "باقي \(Common.pages(left)) من وِردك" }
        static let shieldBody = "هذا اختيارك، وجوالك يفتح بعد قراءة اليوم."
        static func emergencyCount(_ n: Int) -> String { "طوارئ (\(n.ar) متبقية)" }
        static let openReader = "فتح المصحف"
        static let emergency = "فتح مؤقت لـ ٥ دقائق"
        static func emergencyLeft(_ n: Int) -> String { "متبقٍ اليوم: \(n.ar)" }
        // The «القفل» tab (new: proofread).
        static let tab = "القفل"
        static let title = "تطبيقاتك بعد قراءة اليوم"
        static let subtitle = "تختار التطبيقات، وتبقى مقفلة كل يوم حتى تتمّ قراءة اليوم."
        static let accessTitle = "يحتاج القفل إذنًا من Apple"
        static let accessBody = "يعمل القفل عبر «مدة استخدام الجهاز». ستسأل Apple مرتين، ولا نرى ما تفعله في تطبيقاتك."
        static let accessFailed = "لم يكتمل الإذن. تمكن المحاولة مرة أخرى من هنا."
        static let allow = "السماح"
        static let lockedTitle = "مقفلة الآن"
        static func lockedBody(_ left: Int) -> String { "باقي \(Common.pages(left))" }
        static let openTitle = "مفتوحة"
        static let openBody = "تمّت قراءة اليوم، تقبّل الله."
        static let briefTitle = "مفتوحة مؤقتًا"
        static let briefBody = "تُقفل من جديد بعد ٥ دقائق."
        static let offTitle = "القفل متوقف"
        static let offBody = "يبقى جوالك هادئًا حتى تتمّ قراءة اليوم."
        static let appsTitle = "التطبيقات المختارة"
        static let callsNote = "المكالمات لا تُقفل أبدًا."
        static func chosen(_ n: Int) -> String { "\(n.ar) مختارة" }
        static let chooseApps = "اختيار التطبيقات"
        static let changeApps = "تعديل الاختيار"
        static func freeLimit(_ n: Int) -> String { "المجاني يقفل حتى \(n.ar) تطبيقات، ومع بلس بلا حدّ." }
        static let shortTitle = "فتح مؤقت"
        static let shortButton = "٥ دقائق"
        static let resetTitle = "يبدأ القفل كل يوم"
        static let resetBody = "مع بداية اليوم الجديد للقراءة."
        static let privacy = "قائمة التطبيقات تبقى على جوالك ولا تصلنا."
        // Onboarding step.
        static let stepTitle = "تطبيقاتك تنتظر قراءتك"
        static let stepSubtitle = "تختار التطبيقات المُلهية، وتبقى مقفلة كل يوم حتى تتمّ قراءة اليوم."
        static let stepPoints = ["التطبيقات التي تختارها فقط", "المكالمات لا تُقفل أبدًا", "فتح مؤقت لـ ٥ دقائق عند الحاجة", "كل شيء يبقى على جوالك"]
        static let stepNote = "ستسأل Apple مرتين، ثم تختار التطبيقات."
        static let stepPrimary = "تفعيل القفل"
    }
}

// MARK: Onboarding v2 (after studying Sukoon's flow; see design/research/sukoon-onboarding.md)

extension Copy.Common {
    static func hours(_ n: Int) -> String {
        switch n {
        case 1: return "ساعة واحدة"
        case 2: return "ساعتان"
        case 3...10: return "\(n.ar) ساعات"
        default: return "\(n.ar) ساعة"
        }
    }
    static func minutes(_ n: Int) -> String {
        switch n {
        case 1: return "دقيقة واحدة"
        case 2: return "دقيقتان"
        case 3...10: return "\(n.ar) دقائق"
        default: return "\(n.ar) دقيقة"
        }
    }
    static let back = "رجوع"
}

extension Copy.Onboarding {
    static let haveCode = "عندي رمز دعوة من أهلي"

    static let whoTitle = "لمن هذه الخطة؟"
    static let whoSubtitle = "حتى نجهّز الخطة المناسبة، ويمكنك التغيير لاحقًا."
    static let whoMe = "لي"
    static let whoMeLine = "وِردي اليومي وختمتي"
    static let whoMeBody = "خطة على قدرك، وتذكير لطيف بعد كل صلاة."
    static let whoFamily = "لي ولأهلي"
    static let whoFamilyLine = "ختمة البيت"
    static let whoFamilyBody = "نوزّع الأجزاء الثلاثين بينكم، وتضيء نافذة في البيت مع كل جزء."

    static let nameTitle = "بماذا نناديك؟"
    static let nameSubtitle = "الاسم الأول يكفي."
    static let namePlaceholder = "اسمك"
    static let avatarLabel = "صورتك في البيت"
    static let namePrivacy = "يبقى اسمك في جوالك، ولا يراه إلا أهل حلقتك إن انضممت لحلقة."

    static let hopeTitle = "ما أكثر ما ترجوه؟"
    static let hopeSubtitle = "اختر الأقرب إلى قلبك."
    static let hopes: [(id: String, icon: String, title: String)] = [
        ("ramadan", "moon.stars.fill", "أختم القرآن في رمضان"),
        ("steady", "calendar", "وِرد ثابت لا ينقطع"),
        ("return", "arrow.uturn.backward", "أعود للقرآن بعد انقطاع"),
        ("family", "house.fill", "نختم معًا في البيت"),
    ]

    static let obstaclesTitle = "وما الذي يقف في الطريق؟"
    static let obstaclesSubtitle = "اختر كل ما ينطبق عليك."
    static let obstacles: [(id: String, icon: String, title: String)] = [
        ("fade", "chart.line.downtrend.xyaxis", "أبدأ بحماس ثم أتوقف"),
        ("behind", "calendar.badge.exclamationmark", "يفوتني يوم فأستسلم"),
        ("forget", "bell.slash.fill", "أنسى وسط زحمة اليوم"),
        ("phone", "iphone", "الجوال يأخذ وقتي"),
        ("unsure", "questionmark", "لا أعرف كم أقرأ كل يوم"),
    ]
    static let thatsMe = "نعم، هذا أنا"

    static let phoneTitle = "كم ساعة يبقى الجوال في يدك يوميًا؟"
    static let phoneSubtitle = "تقدير صادق يكفي."
    static let phoneUnit = "يوميًا"
    static func phoneReaction(_ h: Int) -> String {
        switch h {
        case ...2: return "أقل من أكثر الناس، ما شاء الله."
        case 3...5: return "قريب من المتوسط، ويتجمّع أسرع مما نظن."
        default: return "كثير منا هكذا. لنأخذ منه قليلًا للقرآن."
        }
    }

    static let costTitle = "وقتك، بالأرقام"
    static let costSubtitle = "حسبناه من جوابك."
    static let costWeek = "كل أسبوع"
    static let costYear = "كاملًا في السنة"
    /// "in N days" with the genitive dual: في يوم واحد / في يومين / في ٥ أيام.
    static func inDays(_ days: Int) -> String {
        switch days {
        case 1: return "يوم واحد"
        case 2: return "يومين"
        default: return Copy.Common.days(days)
        }
    }
    static func costKhatm(_ days: Int) -> String { "بوقت جوالك هذا تختم القرآن كاملًا في \(inDays(days))" }
    static func costRamadan(_ minutes: Int, _ percent: Int) -> String {
        "وختمة رمضان تحتاج نحو \(Copy.Common.minutes(minutes)) يوميًا، أي \(percent.ar)٪ فقط من وقت جوالك."
    }
    static let costNote = "بحساب دقيقتين للصفحة تقريبًا."
    static let costHope = "لم يفُت شيء. وهذا ما سنفعله معًا."
    static let costShare = "مشاركة"
    static func costShareText(_ h: Int, _ days: Int) -> String {
        "جوالي \(Copy.Common.hours(h)) يوميًا، وبنفس الوقت أختم القرآن في \(inDays(days)). أجرّب «ختمة البيت» هذا رمضان."
    }
    static let showMeHow = "أرِني كيف"

    static func changesTitle(_ name: String) -> String { name.isEmpty ? "هذا ما سيتغيّر معنا" : "\(name)، هذا ما سيتغيّر معنا" }
    static let changesSubtitle = "كل ما اخترته له حلّ هنا."
    static let benefits: [String: (icon: String, title: String, body: String)] = [
        "fade": ("square.stack.3d.up.fill", "قليل يتكرر", "صفحات قليلة بعد كل صلاة، لا جلسة طويلة تُثقلك."),
        "behind": ("arrow.triangle.2.circlepath", "إن فاتك يوم، فلا لوم", "نوزّع ما فاتك على الأيام الباقية بهدوء، أو نؤجّل الختمة أسبوعًا."),
        "forget": ("bell.badge.fill", "تذكير في وقته", "بعد الأذان بدقائق، ومعه عدد الصفحات المطلوبة."),
        "phone": ("door.left.hand.open", "القرآن أولًا", "الباب على شاشتك لا يُفتح إلا بعد قراءتك، فتبدأ يومك بالأهم."),
        "unsure": ("list.number", "خطة واضحة كل يوم", "كم تقرأ اليوم، وأين تنتهي، وكم بقي لختمتك."),
        "family": ("house.fill", "بيت العائلة", "لكل جزء نافذة تضيء حين يُقرأ، والختمة تكتمل بكم."),
    ]

    static let planWhenTitle = "متى تقرأ؟"
    static let planWhenSubtitle = "اختر الصلوات التي تقرأ بعدها، ونقسّم الصفحات عليها."
    static let planPickOne = "اختر صلاة واحدة على الأقل."

    static let tryTitle = "جرّبها الآن"
    static let trySubtitle = "اقرأ سورة العصر آيةً آية، والمس كل آية بعد قراءتها."
    static let tryWait = "على مهلك…"
    static let tryDone = "هكذا كل يوم: تقرأ، فيُفتح الباب."

    static let notifyNoAds = "ولا نرسل عروضًا ولا إعلانات، ولا نتتبّعك."

    static func building(_ name: String) -> String { name.isEmpty ? "نجهّز خطتك…" : "نجهّز خطة \(name)…" }
    static func buildingPrayerTimes(_ city: String) -> String { "أوقات الصلاة في \(city)" }
    static func buildingSplit(_ pages: Int) -> String { "توزيع \(Copy.Common.pages(pages)) على صلواتك" }
    static let buildingReminders = "تذكير بعد كل صلاة"
    static let buildingHouse = "بيت العائلة جاهز للدعوة"
    static func readyTitle(_ name: String) -> String { name.isEmpty ? "خطتك جاهزة" : "خطة \(name) جاهزة" }
    static let readySubtitle = "بداية هادئة، وتغيّرها متى شئت."
    static func readyRamadan(_ days: Int) -> String { "يبدأ رمضان بعد \(Copy.Common.days(days))، وتبدأ الختمة فيه تلقائيًا. حتى ذلك الحين: ٥ صفحات يوميًا للتهيئة." }
    static let readyFamily = "بعدها مباشرة: ننشئ بيت العائلة وتدعو أهلك."
    static let readyJoin = "بعدها مباشرة: تُدخل رمز الدعوة وتنضم لبيت أهلك."
    static let readyGo = "ممتاز"

    static let trialToday = "اليوم"
    static let trialTodayBody = "كل أدوات بلس مفتوحة"
    static let trialDay2 = "اليوم الثاني"
    static let trialDay2Body = "نذكّرك قبل نهايتها"
    static let trialDay3 = "اليوم الثالث"
    static let trialDay3Body = "يبدأ الاشتراك، والإلغاء قبله متاح"
}

extension Copy.Notify {
    static let trialTitle = "تجربة بلس تنتهي غدًا"
    static let trialBody = "إن لم ترغب في الاستمرار، ألغِ الاشتراك من إعدادات Apple قبل نهاية التجربة."
}
