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

    enum Common {
        static let start = "لنبدأ"
        static let next = "التالي"
        static let ok = "تمام"
        static let later = "لاحقًا"
        static let skip = "تجاوُز"            // a verbal noun; «تخطّي» reads as a feminine imperative
        static let done = "تمّ"
        static let cancel = "إلغاء"
        static let close = "إغلاق"
        static let retry = "إعادة المحاولة"
        /// Exact 1/2 have their own forms; larger counts follow their last two digits.
        /// Endings 00–02 take the unmarked singular: ١٠٠ يوم, ١٠٦ أيام, ١١١ يومًا.
        static func counted(_ n: Int, one: String, two: String, plural: String,
                            singular: String, countedSingular: String? = nil) -> String {
            if n == 1 { return one }
            if n == 2 { return two }
            let ending = n % 100
            let noun = (3...10).contains(ending) ? plural :
                (ending < 3 ? singular : (countedSingular ?? singular))
            // A no-break space: a count never ends one line with its noun on the next («٢١ | صفحة» at large text).
            return "\(n.ar)\u{00A0}\(noun)"
        }
        /// A price (or any short figure) kept on one line: StoreKit's «٩٩ ر.س» has a plain space.
        static func unbroken(_ s: String) -> String { s.replacingOccurrences(of: " ", with: "\u{00A0}") }
        static func pages(_ n: Int, afterPreposition: Bool = false) -> String {
            counted(n, one: "صفحة واحدة", two: afterPreposition ? "صفحتين" : "صفحتان",
                    plural: "صفحات", singular: "صفحة")
        }
        /// The word that goes with a number of pages drawn apart from it, large. One and two have no number
        /// beside them in Arabic («صفحة واحدة», «صفحتان»): there `pages` says the whole of it.
        static func pageNoun(_ n: Int) -> String { (3...10).contains(n % 100) ? "صفحات" : "صفحة" }
        static func days(_ n: Int) -> String {
            counted(n, one: "يوم واحد", two: "يومان", plural: "أيام", singular: "يوم", countedSingular: "يومًا")
        }
        /// After a noun it belongs to: «مواظبة يومين». Only the dual changes its written form.
        static func ofDays(_ n: Int) -> String { n == 2 ? "يومين" : days(n) }
        static func people(_ n: Int) -> String {
            counted(n, one: "شخص واحد", two: "شخصان", plural: "أشخاص", singular: "شخص", countedSingular: "شخصًا")
        }
    }

    enum Onboarding {
        static let welcomeTitle = "القرآن أولًا،\nثم جوالك"
        /// Until the lock ships, the welcome promises only what the app does.
        static let welcomeTitleNoLock = "قرآنك كل يوم،\nبعد كل صلاة"
        static let welcomeBody = "ختمة كاملة في رمضان وبعده، وحدك أو مع أهلك."
        static let welcomeBodyWithLock = "تطبيقاتك المُلهية تنتظر حتى تكتمل قراءة اليوم. بعدها يعود جوالك كما كان."
        static let welcomeFree = "المصحف والتذكير وبيت العائلة مجانًا. وبلس اشتراك اختياري لمزايا إضافية."

        /// Under the day's total: what those pages come to.
        static func khatmahsInRamadan(_ n: Int) -> String {
            n == 1 ? "ختمة كاملة في رمضان" : n == 2 ? "ختمتان في رمضان" : "\(n.ar) ختمات في رمضان"
        }
        static func khatmahEvery(_ pages: Int) -> String {
            let days = Int((Double(Quran.pageCount) / Double(max(1, pages))).rounded(.up))
            if days == 1 { return "ختمة كل يوم" }
            if days <= 45 { return "ختمة كل \(Common.ofDays(days))" }
            let months = Int((Double(days) / 29.5).rounded())
            switch months {
            case ...2: return "ختمة كل شهرين"
            case 3...10: return "ختمة كل \(months.ar) أشهر"
            default: return "ختمة كل \(months.ar) شهرًا"
            }
        }
        static let planTitle = "كم صفحة بعد كل صلاة؟"
        static let inADay = "في اليوم"
        static let noPages = "بلا قراءة"
        /// VoiceOver: how far along setup is.
        static func step(_ n: Int, of total: Int) -> String { "الخطوة \(n.ar) من \(total.ar)" }
        static let goalSubtitleFamily = "لقراءتك أنت، وما تقرؤه من أجزائك يُحسب في الختمتين."
        static let goalDaily = "قراءة يومية ثابتة"

        static func planLine(_ pages: Int) -> String { "\(Common.pages(pages)) يوميًا" }

        static let locationTitle = "ما مدينتك؟"
        static let locationBody = "لمعرفة مواقيت الصلاة."
        static let useMyLocation = "تحديد موقعي"
        static let useMyLocationLine = "الأسرع، بضغطة واحدة"
        static let pickCityLine = "من قائمة المدن"
        /// Under «تحديد موقعي» in the list of cities, when the phone couldn't say where it is.
        static let locationUnknown = "تعذّر تحديد الموقع. يمكن اختيار أقرب مدينة."
        static let pickCity = "اختيار المدينة"
        /// A search in the cities that finds none.
        static let cityNothing = "لا نتائج. يمكن اختيار أقرب مدينة."

        static let notifyTitle = "تذكير لطيف"
        static let notifyBody = "عند كل صلاة، ومرة في المساء إن بقيت صفحات."
        static let continueFree = "متابعة بالنسخة المجانية"
        static let notifyAllow = "تفعيل التذكير"
    }

    enum Home {
        /// Tab bar label.
        static let tab = "الرئيسية"
        static let continueReading = "متابعة القراءة"
        /// "٦ من ٢١": words, not a slash, so it can't be read backwards in a right-to-left line.
        static func progress(_ read: Int, _ target: Int) -> String { "\(read.ar) من \(target.ar)" }
        static let wirdLabel = "قراءة اليوم"
        // No counts of pages: the day's are on the card above, and nine numbers answered the day someone felt behind.
        static let catchUpTitle = "وزّعنا ما فات على الأيام الباقية."
        static func finishMoved(until: String) -> String { "موعد الختمة الآن \(until)." }
        static func catchUpLighter(until: String) -> String { "تمديد الختمة حتى \(until)" }
        static func pagesLeft(_ n: Int) -> String { "المتبقّي: \(Common.pages(n))" }
        /// The phone is full and what was read isn't on it yet. It's saved by itself once there is room.
        static let notSaved = "تعذّر حفظ القراءة. يُرجى إخلاء بعض المساحة على الجوال لتُحفظ تلقائيًا."
        /// The saved reading is there and can't be opened. (New: proofread.)
        static let recordUnread = "تعذّر فتح سجلّ القراءة الآن، ولم يتغيّر فيه شيء. يمكن إعادة المحاولة، أو إعادة تشغيل الجوال."
        static let wirdDone = "اكتملت قراءة اليوم"
        /// From Maghrib, with a run that tonight would end.
        static func keepsRun(_ pages: Int, _ days: Int) -> String { "المتبقّي: \(Common.pages(pages)) لتستمرّ مواظبة \(Common.ofDays(days))" }
        static func runLost(_ days: Int) -> String { "انطفأت مواظبة \(Common.ofDays(days))" }
        static let runLostLine = "أيامك الماضية محفوظة، وقراءة اليوم تُشعلها من جديد."
        /// Asked when a prayer is tapped before its time (it can still be logged, for joining prayers).
        static func earlyPrayerTitle(_ slot: PrayerSlot) -> String { "لم يدخل وقت صلاة \(Prayer.name(slot)) بعد" }
        /// Only under the two prayers that are joined with the one before them: said of Fajr, Dhuhr or Maghrib it
        /// was wrong.
        static func earlyPrayerBody(_ slot: PrayerSlot) -> String? {
            slot == .asr || slot == .isha ? "يمكن تسجيلها الآن لمن جمعها مع ما قبلها، كالمسافر." : nil
        }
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
        static let noWirdToday = "لا قراءة محدّدة اليوم"
        /// After a finished khatmah (in Ramadan once it's read early, or any time after): a light
        /// daily wird keeps the habit, with one button for it.
        static let khatmahDoneLight = "تمّت الختمة، وتستمرّ المواظبة بقراءة خفيفة"
        /// The daily choice once the plan is finished: secondary, under the reading row.
        static let lightWird = "بدء قراءة يومية من \(Common.pages(5))"
        /// Eid and Shawwal with the Ramadan khatmah unfinished: what's left of it, the way into
        /// «إكمال ختمة رمضان». Two rounds say «ختمتَي». New: the owner proofreads.
        static func ramadanLeftover(_ pages: Int, rounds: Int = 1) -> String {
            let plan = rounds == 1 ? "ختمة رمضان" : (rounds == 2 ? "ختمتَي رمضان" : "ختمات رمضان")
            return "بقيت \(Common.pages(pages)) من \(plan)"
        }
        static let restToday = "استراحة اليوم"
        static let pausedToday = "اليوم يوم استراحة، ومواظبتك محفوظة"
        static let khatmahTitle = "ختمتك"
        /// Before Ramadan, on the warm-up: the khatmah card says what is coming, not warm-up progress that 1 Ramadan
        /// would take back to zero.
        static let ramadanKhatmahTitle = "ختمة رمضان"
        static let ramadanKhatmahStarts = "تبدأ من الفاتحة في أول يوم من رمضان."
        static func khatmahFinish(_ day: Int, month: String) -> String { "موعد الختمة: \(day.ar) \(month)" }
        /// Parts read out of every part in the plan: «قرأت ١٢ من ٣٠ جزءًا», or «من ٦٠» for two
        /// khatmahs, so the words match the bar under the same title.
        /// Never «قرأت ٠»: a lone Arabic zero reads as a dot, and the first day deserves better.
        static func juzRead(_ done: Int, of total: Int) -> String {
            done == 0 ? "\(total.ar) جزءًا بانتظارك" : "قُرئ \(done.ar) من \(total.ar) جزءًا"
        }
        static func khatmahRemaining(_ pages: Int) -> String { "بقيت \(Common.pages(pages)) لإتمام الختمة" }
        static let continueRemaining = "متابعة الصفحات المتبقّية"
        static let readOnPaper = "قرأتُها من المصحف الورقي"
        static let confirmPaperTitle = "هل قُرئت الصفحات المتبقّية كلها في مصحف ورقي؟"
        static let confirmPaperBody = "تُحسب هذه الصفحات للختمة فقط، ولا تُضاف إلى قراءة اليوم."
        static let confirmPaper = "تأكيد إتمام الختمة"
        static let goBack = "العودة إليه"
        static func khatmahLeftAt(_ name: String, _ page: Int) -> String { "موضع ختمتك: \(Reader.sura(name))، \(Reader.page(page))" }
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
        static let andAppsOpen = "، ثم تُفتح تطبيقاتك"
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
        static func dated(_ title: String, date: String) -> String { "\(title)، \(date)" }
        static func confirm(_ slot: PrayerSlot) -> String { "تأكيد صلاة \(Prayer.name(slot))" }
        static let dismissConfirmation = "إغلاق بلا تسجيل"
        static let running = "وقفتك مستمرة"
        static let howLong = "ما مدّة الوقفة؟"
        static let oneMinute = "دقيقة"
        static func minutes(_ n: Int) -> String {
            Common.counted(n, one: "دقيقة واحدة", two: "دقيقتان", plural: "دقائق", singular: "دقيقة")
        }
        static func apps(_ n: Int) -> String {
            Common.counted(n, one: "تطبيق واحد", two: "تطبيقان", plural: "تطبيقات", singular: "تطبيق", countedSingular: "تطبيقًا")
        }
        static func locksNote(_ n: Int) -> String { "القفل أثناء الصلاة: \(apps(n))" }
        static let noLockNote = "القفل غير مفعّل، فتبقى التطبيقات مفتوحة أثناء الوقفة"
        static let begin = "بدء الوقفة"
        static let activeTitle = "وقفتك"
        static let untilEnd = "المتبقّي من الوقفة"
        /// VoiceOver: the clock in words; its digits alone sound like a time of day.
        static func spokenLeft(_ seconds: TimeInterval) -> String {
            seconds < 60 ? Common.underAMinute : minutes(Int((seconds / 60).rounded(.up)))
        }
        static let steps = ["هدوء", "وضوء", "صلاة"]
        /// VoiceOver: which of the three steps the pause is at.
        static func stepNow(_ step: String) -> String { "الآن: \(step)" }
        static func locked(_ n: Int) -> String { "التطبيقات المقفلة: \(n.ar)" }
        static let lockedUntilReading = "تبقى التطبيقات مقفلة حتى تكتمل قراءة اليوم"
        static let finish = "أنهيتُ صلاتي"
        /// Where the clock was, once the time is up.
        static let askPrayed = "هل تمّت الصلاة؟"
        static let ended = "انتهت الوقفة"
        static func logged(_ slot: PrayerSlot?) -> String {
            slot.map { "سُجّلت صلاة \(Prayer.name($0))" } ?? "انتهت الوقفة"
        }
        static let appsOpen = "عادت تطبيقاتك"
    }

    enum Season {
        static let maybeQadr = "لعلّها ليلة القدر"
        /// Even nights of the last ten, on Home's way into the nights' page.
        static func lastTenNight(_ n: Int) -> String { "\(night(n))، من العشر الأواخر" }
        static func night(_ n: Int) -> String { "ليلة \(n.ar)" }
        static func preRamadan(_ days: Int) -> String { days == 1 ? "رمضان غدًا" : "رمضان بعد \(Copy.Onboarding.inDays(days))" }   // genitive: بعد يومين
        static func eid(_ day: Int) -> String { "عيدكم مبارك" }
        static let eidBody = "تقبّل الله منا ومنكم"
        /// The evening of 29 Ramadan: tomorrow is Eid or the 30th, as the moon is sighted.
        static let eidMoon = "ليلة العيد إن ثبتت رؤية الهلال في بلدك"
        static let possibleEid = "قد يكون العيد غدًا إن ثبتت رؤية الهلال في بلدك"
        /// What the button does, not the news: «لم تثبت الرؤية» on it read as an announcement.
        static let moonNotSeen = "حساب رمضان ٣٠ يومًا"
        static let moonSeen = "حساب رمضان ٢٩ يومًا"
        static let eidTomorrow = "غدًا عيد الفطر"
        static let ramadanTomorrow = "غدًا ٣٠ رمضان"
        static let eidToday = "اليوم عيد الفطر"
        static let ramadanToday = "اليوم ٣٠ رمضان"
        static let moonChange = "تغيير"
        static let moonChangeLabel = "تغيير موعد العيد"
    }

    enum Reader {
        static let tab = "المصحف"
        static func spokenVerse(_ n: Int, _ body: String) -> String { "الآية \(n.ar)، \(body)" }
        static let currentVerse = "الآية الحالية"
        static let startHere = "تبدأ القراءة من هذه الآية."
        static let continueBasmala = "متابعة"
        /// VoiceOver: what a double tap on a card does.
        static let basmalaHint = "الانتقال إلى أول آية"
        static func page(_ n: Int) -> String { "صفحة \(n.ar)" }
        static func juz(_ n: Int) -> String { "الجزء \(n.ar)" }
        /// «ختمة البيت» is the app's name; the house's khatmah is «الختمة المشتركة».
        static func familyPart(_ n: Int) -> String { "\(juz(n)) من الختمة المشتركة" }
        static let versesDone = "تمّت قراءة الآيات"
        static let partDone = "تمّ الجزء"
        /// The family part open in the reader stopped being yours: the page stays put.
        static let partMoved = "تغيّر توزيع الأجزاء"
        static let familyFinished = "تمّت الختمة المشتركة، الحمد لله"
        static let backToFamily = "العودة إلى العائلة"
        static func sura(_ name: String) -> String { "سورة \(name)" }
        static let keepReading = "متابعة القراءة"
        static let toHome = "العودة إلى الرئيسية"
        static let backHome = "العودة"
        static let khatmahDone = "تمّت الختمة، تقبّل الله"
        static let khatmahBody = "ما أجمل البدء بختمة جديدة."
        static let newKhatmah = "بدء ختمة جديدة"
        static let fontSize = "حجم الخط"
        static let theme = "المظهر"
        static let themeAuto = "تلقائي"
        static let themePaper = "ورقي"
        static let themeNight = "ليلي"
        static let source = "نصّ المصحف من مشروع تنزيل (tanzil.net) — برواية حفص عن عاصم، بالرسم العثماني."
        // Verse cards (new: proofread).
        static let suraIndex = "الفهرس"
        static let indexSuras = "السور"
        static let indexParts = "الأجزاء"
        static let youAreHere = "أنت هنا"
        static let indexSearch = "اسم السورة أو رقمها أو رقم الصفحة"
        static let indexNothing = "لا نتائج. يمكن البحث باسم السورة أو رقمها، أو برقم الصفحة."
        /// Under a juz in the index: where it opens.
        static func juzOpens(_ sura: String, page n: Int) -> String { "من سورة \(sura)، \(page(n))" }
        /// VoiceOver, on the next page's edge under this one, and the button under the mushaf's last page.
        static func markPage(_ n: Int) -> String { "قرأتُ \(page(n))" }
        /// On the next page's edge, under this one: how it comes up, and once pulled far enough, what letting go does.
        static func pullUpAfter(_ page: Int) -> String { "السحب للأعلى يسجّل قراءة \(self.page(page))" }
        static let pullUp = "تُفتح بالسحب للأعلى"
        static func letGoAfter(_ page: Int) -> String { "تُفتح برفع الإصبع، وتُحسب \(self.page(page))" }
        static let letGo = "تُفتح برفع الإصبع"
        /// VoiceOver: what pressing there does, without the pulling.
        static func turnsTo(_ next: Int) -> String { "الانتقال إلى \(page(next))" }
        /// VoiceOver, on the page's number once the page counts.
        static let pageRead = "مقروءة"
        /// Under the bar while reading for the house: the part's own pages.
        static func partPages(_ read: Int, _ total: Int) -> String {
            read == 0 ? "\(Common.pages(total)) في هذا الجزء" : "\(read.ar) من \(Common.pages(total, afterPreposition: true))"
        }
        static func suraProgress(_ read: Int, _ total: Int) -> String { "\(read.ar) من \(ayas(total, afterPreposition: true))" }
        static let suraDone = "تمّت السورة"
        static let readAgain = "قراءة السورة من جديد"
        /// VoiceOver: a sideways swipe moves its focus, so there a double tap marks the verse.
        static let markVerseHint = "تسجيل قراءتها والانتقال إلى الآية التالية"
        /// Names short enough to say to Voice Control, unvowelled as speech is written down: a card's spoken
        /// label is the whole verse. The verse being read also answers to «قرأتها».
        static func voiceNames(_ n: Int?, reading: Bool) -> [String] {
            guard let n else { return [continueBasmala] }
            return reading ? ["قرأتها", "الآية \(n.ar)"] : ["الآية \(n.ar)"]
        }
        /// Under the verse being read, the first few times.
        static let swipeHow = "بعد قراءة الآية، يمكن سحبها يمينًا أو يسارًا"
        static let unmarkVerse = "تراجُع"
        /// In the slot a card leaves when it's read; the sura is named when another one is open.
        static func aya(_ n: Int, of sura: String?) -> String { sura.map { "الآية \(n.ar) من \(self.sura($0))" } ?? "الآية \(n.ar)" }
        static let basmala = "البسملة"
        static let unmarkBasmala = "العودة إلى البسملة"
        /// VoiceOver: the same arrow stands beside every verse read.
        static func unmarkAya(_ n: Int) -> String { "إلغاء تسجيل الآية \(n.ar)" }
        /// VoiceOver, on the slot that leads back to a verse passed over.
        static func backToAya(_ n: Int) -> String { "العودة إلى الآية \(n.ar)" }
        static let nextSura = "السورة التالية"
        /// To the khatmah's place, after reading somewhere else.
        static func backTo(_ name: String) -> String { "العودة إلى \(sura(name))" }
        /// The button once a sura is done.
        static func onTo(_ name: String) -> String { "\(nextSura): \(name)" }
        /// The verse's menu (held down). The words between the brackets are the mushaf's own.
        static let markVerse = "تمّت قراءتها"
        static let readFromHere = "القراءة من هنا"
        static let copyVerse = "نسخ الآية"
        static let shareVerse = "مشاركة الآية"
        static func quote(_ text: String, sura: String, aya: Int) -> String { "﴿\(text)﴾ [\(sura): \(aya.ar)]" }
        static func ayas(_ n: Int, afterPreposition: Bool = false) -> String {
            Common.counted(n, one: "آية واحدة", two: afterPreposition ? "آيتين" : "آيتان", plural: "آيات", singular: "آية")
        }
        static let layout = "طريقة العرض"
        static let layoutVerses = "آيةً آيةً"
        static let layoutPages = "صفحات المصحف"
        static let settings = "إعدادات القراءة"
        static func todayPages(_ read: Int, _ target: Int) -> String {
            read == 0 ? "اليوم: \(Common.pages(target))" : "اليوم \(read.ar) من \(Common.pages(target, afterPreposition: true))"
        }
        static let readTitle = "الآيات المقروءة"
        static let readHint = "سحب الآية جانبًا أو زر التراجُع يُلغي علامة القراءة."
    }

    enum Circle {
        /// Tab bar label and the Home section that leads to it.
        static let tab = "العائلة"
        static let invite = "دعوة الأهل والأصحاب"
        static func inviteMessage(code: String, link: String) -> String {
            let invitation = "دعوة للانضمام إلى بيتنا في «ختمة البيت»، لنختم القرآن معًا 🤍"
            // The page's link (Config.invitePageURL) has a line of its own: beside the code the two make one
            // left-to-right run, and the code lands at its far end, away from «الرمز».
            return link.hasPrefix("https") ? "\(invitation)\nالرمز: \(code)\n\(link)" : "\(invitation) الرمز: \(code) — \(link)"
        }
        static let khatmahTitle = "الختمة المشتركة"
        static func juzDone(_ done: Int) -> String { "\(done.ar) من ٣٠ جزءًا" }
        static let createTitle = "بيت جديد"
        /// The Family tab before there is a house: not "بيت جديد" too, which the create sheet opens with
        /// right over it.
        static let emptyTitle = "بيت العائلة"
        static let createBody = "بيت يجمع الأهل أو الأصحاب. نوزّع الأجزاء الثلاثين بينكم، ويرى الجميع ما قُرئ وما بقي."
        static let createButton = "إنشاء البيت"
        static let joinButton = "عندي رمز"
        static let joinAction = "الانضمام"
        // Each field has its name above it (it stays while typing) and an example inside.
        static let nameLabel = "اسم البيت"
        static let namePlaceholder = "مثلًا: عائلة أبي خالد"
        static let yourNameLabel = "اسمك كما يراه أهلك"
        static let yourName = "اسمك"
        /// Under an empty name: says the button waits for it, kindly.
        static let yourNameHint = "نحتاج إلى اسم أو لقب يعرفه أهل البيت."
        static let dedicationLabel = "إهداء الختمة (اختياري)"
        static let dedicationPlaceholder = "مثلًا: لروح الوالد رحمه الله"
        static let shareCard = "مشاركة بطاقة البيت"
        static let cardFooter = "تنزيل «ختمة البيت» من App Store، ثم إدخال الرمز"
        static let codeLabel = "رمز الدعوة"
        static let you = "أنت"
        static let joinSoon = "يتطلّب الانضمام بالرمز اتصالًا بالخادم، وسيُتاح قريبًا."
        static let joinFailed = "لم نجد بيتًا بهذا الرمز، أو اكتمل عدد أفراده. يُرجى التحقّق من الرمز والمحاولة مرة أخرى."
        /// The house's file on the phone can't be read. The next sync usually brings the house back; otherwise its
        /// code does.
        static let unmatched = "تعذّرت قراءة بيانات البيت على جوالك. إن لم يظهر البيت بعد قليل، يمكن الانضمام إليه من جديد برمزه."
        static let leaveNotSaved = "تعذّر حفظ طلب المغادرة. يُرجى إعادة المحاولة قبل إغلاق التطبيق."
        static let storageFailed = "تعذّر الوصول إلى بيانات البيت. يُرجى فتح التطبيق من جديد."
        /// The phone is full. Never «open the app again» here: what isn't saved yet would go with it.
        static let notSaved = "تعذّر حفظ بيانات البيت. يُرجى إخلاء بعض المساحة على الجوال لتُحفظ تلقائيًا."
        static let connectionLost = "انقطع ارتباط هذا الجوال بالبيت. يمكن الانضمام من جديد برمز الدعوة."
        static let nameTooLong = "الاسم طويل جدًا. يُرجى اختصاره."
        static let offline = "تعذّر الاتصال الآن. تغييراتك محفوظة على جوالك، وسنعيد المحاولة تلقائيًا."
        /// The server answers «not now» (too busy, or down): the phone's own connection is fine, and nothing is lost.
        static let unavailable = "الخدمة غير متاحة مؤقتًا. تغييراتك محفوظة على جوالك، وسنعيد المحاولة تلقائيًا."
        /// The same, for what isn't kept: joining, changing the code, removing someone.
        static let tryLater = "الخدمة غير متاحة مؤقتًا. يُرجى المحاولة بعد قليل."
        /// Ten wrong codes in an hour.
        static let tooManyTries = "كثرت المحاولات. يُرجى المحاولة بعد ساعة."
        static let rejected = "تعذّر حفظ أحد التغييرات، فأُلغي. يُرجى المحاولة مرة أخرى."
        /// The server answered, but not with yes or no: nothing is lost, and it goes on trying.
        static let notAccepted = "تغييرك محفوظ على جوالك، ولم يقبله الخادم بعد. سنعيد المحاولة تلقائيًا."
        /// The owner removed this member (which also changes the house's code).
        static func membershipEnded(_ house: String) -> String {
            "انتهت عضويتك في «\(house)». قراءتك محفوظة على جوالك، وللعودة يلزم رمز جديد من أهل البيت."
        }
        /// Changing the code or removing someone, after the house passed to another of its people.
        static let ownerChanged = "انتقلت إدارة هذا البيت إلى فرد آخر من أهله."
        static let readJuz = "قراءة الجزء"
        /// Says where it was read, so it can't be taken for «قراءة الجزء» above it.
        static let markJuzRead = "قرأتُه من المصحف الورقي"
        /// «مراجعة» reads as revising memorised parts in a Quran app; this is the list of them.
        static let reviewParts = "أجزاؤك"
        static let finishRoundTitle = "بهذا الجزء تكتمل الختمة المشتركة"
        static let confirmPaper = "تأكيد إتمام الختمة"
        static let undo = "تراجُع"
        static let release = "أتركه لغيري"
        static let take = "أتولّى هذا الجزء"
        /// Taking a part a relative holds: their name, and a question before it moves.
        static func transferTitle(_ juz: Int) -> String { "نقل \(Reader.juz(juz)) إليّ؟" }
        static func transferNote(_ name: String) -> String { "سينتقل الجزء من \(name) إليّ." }
        /// Inside the transfer question, whose title and button already say «إليّ».
        static func transferHolder(_ name: String) -> String { "الجزء الآن مع \(name)." }
        static let transferConfirm = "نقل الجزء إليّ"
        /// Details, only while some unfinished part has no one: so it isn't missed.
        static let freeParts = "أجزاء متاحة"
        static let autoNote = "يُحسب الجزء تلقائيًا عند قراءة آياته، هنا أو ضمن قراءتك اليومية."
        static let yours = "جزؤك"
        static func with(_ name: String) -> String { "مع \(name)" }
        static func pageRange(_ from: Int, _ to: Int) -> String { "من صفحة \(from.ar) إلى \(to.ar)" }
        static let legendRead = "مقروء"
        static let legendFree = "متاح لمن يريده"
        static let allMineDone = "أتممت أجزاءك، ما شاء الله"
        static let helpBody = "بقيت للأهل أجزاء، والمساعدة بجزء تُقرّبنا من الختمة."
        static let helpButton = "أساعد"
        static let privacy = "يرى أهل البيت اسمك وصورتك وأجزاءك وقراءتك اليوم، ولا يرى أحد سجلّ صلاتك."  // the same pages and target go to each of your houses (zero on a paused day)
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

        static let defaultName = "بيت العائلة"
        static let avatarTitle = "صورتك في البيت"
        static let codePlaceholder = "الرمز أو رسالة الدعوة كاملة"
        static let codeUnreadable = "لم نجد رمز الدعوة في هذا النص."
        static func formattedCode(_ code: String) -> String {
            code.filter { !$0.isWhitespace && $0 != "-" }.enumerated()
                .map { $0.offset == 4 ? " " + String($0.element) : String($0.element) }.joined()
        }
        static let settings = "إعدادات البيت"
        static let leave = "مغادرة البيت"
        static let leaveConfirm = "مغادرة البيت؟"
        static let leaveBody = "تنتقل أجزاؤك إلى بقية أهل البيت. يلزم الرمز للعودة."
        static let remove = "إزالة من البيت"
        /// VoiceOver: the same button stands beside every name.
        static func removeNamed(_ name: String) -> String { "إزالة \(name) من البيت" }
        static func removeConfirm(_ name: String) -> String { "إزالة \(name) من البيت؟" }
        static let removeBody = "يتغيّر رمز الدعوة وتُلغى الدعوات السابقة."
        static let rotateCode = "تغيير رمز الدعوة"
        static let rotateBody = "يتوقّف الرمز السابق عن العمل."
        static let slowLine = "الاتصال بطيء، والمحاولة مستمرة."
        static let connectionFailed = "تعذّر الاتصال. يُرجى المحاولة لاحقًا."
        static let takenElsewhere = "أصبح الجزء من نصيب أحد أهل البيت، وحُدّثت الأجزاء."
        static let completed = "تمّت الختمة، الحمد لله."
        /// The finished khatmah as a picture to send, and its two lines.
        static let shareKhatmah = "مشاركة الختمة"
        /// Beside «تمّت الختمة، الحمد لله.»; VoiceOver says all of `Reader.newKhatmah`.
        static let newKhatmah = "ختمة جديدة"
        static let cardTitle = "تمّت الختمة"
        static let cardLine = "الحمد لله"
        static let cardFamilyLine = "تمّت ختمتنا المشتركة، الحمد لله"

        // v3 house screen (new: proofread).
        static let familyTitle = "أهل البيت"
        static func completedBefore(_ n: Int) -> String {
            "أتمّ البيت " + Common.counted(n, one: "ختمة", two: "ختمتين", plural: "ختمات", singular: "ختمة") + " من قبل"
        }
        /// A member's parts: a range when they run on («الأجزاء من ٧ إلى ١٢»), else a list; then how many are read.
        /// Under how many more there are, in a row of faces: «٤ / آخرون». VoiceOver hears `othersSpoken`:
        /// read as one phrase, «١١ آخرون» is wrong.
        static func others(_ n: Int) -> String { n == 1 ? "آخر" : n == 2 ? "آخران" : "آخرون" }
        static func othersSpoken(_ n: Int) -> String { "بقية أهل البيت، \(Common.people(n))" }
        /// How many are read is the small bar under it; VoiceOver hears `readParts`.
        static func memberParts(_ parts: [Int]) -> String {
            guard let first = parts.first, let last = parts.last else { return "لا أجزاء بعد" }
            if parts.count == 1 { return "الجزء \(first.ar)" }
            if parts.count == 2 { return "الجزءان \(first.ar) و\(last.ar)" }
            if last - first + 1 == parts.count { return "الأجزاء من \(first.ar) إلى \(last.ar)" }
            return "الأجزاء " + parts.map(\.ar).joined(separator: "، ")
        }
        /// Under a name in the finished khatmah's picture, in a column sixty points wide.
        static func partsPictured(_ parts: [Int]) -> String {
            guard let first = parts.first, let last = parts.last else { return "" }
            if parts.count <= 2 { return memberParts(parts) }
            if last - first + 1 == parts.count { return "الأجزاء \(first.ar)–\(last.ar)" }
            return "\(parts.count.ar) \(parts.count <= 10 ? "أجزاء" : "جزءًا")"
        }
        /// The total already describes an empty or fully read assignment. Speak ranges
        /// with «إلى» so they remain clear even when punctuation isn't announced.
        static func readParts(_ completed: [Int], total: Int) -> String {
            guard !completed.isEmpty, completed.count < total else { return "" }
            let parts = completed.sorted()
            // Three or more in a row as a span; one or two as themselves, all joined by «و» so they stay apart when
            // VoiceOver doesn't pause at commas: «١ و٣ ومن ٥ إلى ٨».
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
        /// The same on every phone, so two relatives see one total. «٢ من ٥» only when everyone has a goal today; when
        /// anyone's is unknown or off (not opened yet, a day off, Shawwal), just how many have finished, so a gap never
        /// reads as falling behind and one early reader is never «١ من ١».
        static func todaySummary(_ circle: ReadingCircle) -> String? {
            let done = circle.doneTodayCount
            guard circle.members.allSatisfy({ $0.todayTarget > 0 }) else {
                return done > 0 ? "إتمام قراءة اليوم: \(Common.people(done))" : nil
            }
            // Nothing to say until someone finishes: every morning opened on «٠ من ٥».
            guard done > 0 else { return nil }
            // A noun, not «أتمّ»: the same for everyone.
            return "إتمام قراءة اليوم: \(Home.progress(done, circle.members.count))"
        }
        static func todayStatus(_ member: CircleMember) -> String {
            // Passive and true for both cases a zero covers (not opened yet today; no goal today).
            guard member.todayTarget > 0 else { return "لم يُسجَّل شيء اليوم" }
            return member.isDoneToday ? doneToday : todayProgress(member.todayPages, member.todayTarget)
        }
        static let doneToday = "اكتملت قراءة اليوم"
        static func todayProgress(_ pages: Int, _ target: Int) -> String {
            // «القراءة» is what hasn't begun, so it fits a man or a woman.
            pages == 0 ? "لم تُسجَّل قراءة اليوم بعد" : "اليوم \(pages.ar) من \(Common.pages(target, afterPreposition: true))"
        }
        /// nil name = me.
        // The family tab.
        static func juzReadSummary(_ done: Int) -> String { done == 0 ? "٣٠ جزءًا بانتظاركم" : "قُرئ \(juzDone(done))" }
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
        /// A house whose owner is still its only member.
        /// A house made a moment ago, or without a connection: its code comes from the server. (New: proofread.)
        static let waitingTitle = "نجهّز البيت"
        static let waitingBody = "يظهر رمز الدعوة هنا عند توفّر الاتصال، والبيت محفوظ على جوالك."
        static let aloneTitle = "البيت جاهز، وينتظر أهله"
        static let aloneBody = "ما قُرئ يبقى، وتتوزّع بقية الأجزاء مع كل من ينضمّ."
        static let details = "التفاصيل"
        static let inviteShort = "دعوة"
        /// Under a name, a house's name or a dedication with a word in it that has no place there (`NameFilter`).
        static let nameRefused = "يُرجى اختيار اسم آخر."
        static let dedicationRefused = "يُرجى كتابة إهداء آخر."
        /// For everyone in the house, not only whoever runs it.
        static let report = "الإبلاغ عن اسم أو إهداء مسيء"
        static let reportHint = "يصلنا البلاغ بالبريد، ونردّ في أقرب وقت."
        /// Asked before the email opens. The answer chosen stands in it in the same words, under the house's id. (New: proofread.)
        static let reportAbout = "موضوع البلاغ"
        static func reportHouse(_ name: String) -> String { "\(nameLabel): \(name)" }
        static func reportDedication(_ words: String) -> String { "الإهداء: \(words)" }
        static func reportName(_ name: String) -> String { "اسم في البيت: \(name)" }
        static func houseID(_ id: String) -> String { "معرّف البيت: \(id)" }
        static let reportSubject = "بلاغ من «ختمة البيت»"
        static let codeCopied = "نُسخ الرمز"
        static let copyHint = "نسخ الرمز"
    }

    /// The Home and Lock Screen widgets («الأدوات» in Apple's Arabic). New: the owner proofreads.
    enum Widget {
        static let left = "المتبقّي اليوم"
        /// Under «قراءة اليوم».
        static let done = "اكتملت"
        static let rest = "استراحة اليوم"
        static let nothing = "لا صفحات اليوم"
        static let nextPrayer = Prayer.next
        /// Before the app has ever been opened there is nothing to show.
        static let empty = "يلزم فتح التطبيق أولًا"
        static let wirdName = "قراءة اليوم"
        static let wirdDescription = "ما بقي من قراءتك اليوم، والبيت يضيء كلما قرأت."
        static let prayersName = "مواقيت الصلاة"
        static let prayersDescription = "مواقيت الصلوات الخمس، وموعد الصلاة القادمة."
        /// In Settings: how to put one on the screen, in Apple's own words for each step.
        static let title = "أدوات الشاشة"
        static let hint = "قراءتك وصلواتك على الشاشة الرئيسية وشاشة القفل"
        static let homeSteps = ["ضغطة مطوّلة على مكان فارغ من الشاشة الرئيسية",
                                "«تعديل»، ثم «إضافة أداة»",
                                "البحث عن «ختمة البيت» واختيار الأداة"]
        static let homeTitle = "على الشاشة الرئيسية"
        static let lockTitle = "على شاشة القفل"
        static let lockSteps = ["ضغطة مطوّلة على شاشة القفل، ثم «تخصيص»",
                                "الضغط على مساحة الأدوات تحت الساعة",
                                "اختيار «ختمة البيت»، ثم اختيار الأداة"]
    }

    enum Record {
        static let title = "سجلّك"
        /// The streak as its number, drawn large, and the words after it. One and two have no digit
        /// in Arabic («يوم واحد», «يومان متتاليان»), so there the words stand alone.
        static func run(_ n: Int) -> (number: String?, words: String) {
            let whole = Home.streak(n)
            guard n > 2, let gap = whole.firstIndex(of: "\u{00A0}") else { return (nil, whole) }
            return (String(whole[..<gap]), String(whole[whole.index(after: gap)...]))
        }
        /// Under the month's bar: the days still to come, today included until it's done.
        static func left(_ days: Int) -> String { "المتبقّي من الشهر: \(Common.days(days))" }
        /// The heads of the calendar's columns, from Sunday, as printed calendars shorten them.
        static let weekdays = ["ح", "ن", "ث", "ر", "خ", "ج", "س"]
        static let weekdayNames = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
        static let complete = "مكتمل"
        static let paused = "استراحة"
        static let incomplete = "لم يكتمل"
        static let future = "يوم قادم"
        static func today(_ state: String) -> String { "اليوم، \(state)" }
        static let longest = "أطول فترة مواظبة"
        static let pages = "صفحات قرأتها"
        static let khatmahs = "ختمات"
    }

    /// The year by its months, and what Plus reads in it.
    enum Year {
        static let title = "سنتك شهرًا بشهر"
        static func summary(_ days: Int) -> String { days > 0 ? "\(Common.days(days)) من القراءة" : "تبدأ بأول يوم مكتمل" }
        static func read(_ n: Int, of length: Int) -> String { "\(n.ar) من \(Common.ofDays(length))" }
        static let seeAll = "عرض السنة كاملة"
        static let forecast = "الختمة بهذه الوتيرة"
        static let forecastAsk = "متى الختمة بهذه الوتيرة؟"
        static let forecastSoon = "يظهر موعد الختمة المتوقّع بعد ٣ أيام من القراءة."
        /// Never «أثبت»: unvowelled it reads as an order, "prove it".
        static let weekdays = "أكثر أيام الأسبوع مواظبة"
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
        static let reminder = "تذكير بالقيام"
        static let reminderTime = "وقت التذكير"
        static let reminderHint = "في ليالي العشر الأواخر، بين العشاء والفجر."
    }

    enum Shawwal {
        static let sixTitle = "صيام الستّ من شوّال"
        /// The fasts kept, as a plain count: «يومان من ٦». New: the owner proofreads.
        static func kept(_ n: Int) -> String {
            // All six kept: a word of acceptance, not a count.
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
        static func keepPacePerDay(_ perDay: Int) -> String { "نحو \(Common.pages(perDay, afterPreposition: true)) يوميًا" }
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
        static let timesTitle = "مواقيت اليوم"
        static let sunrise = "الشروق"
        static let next = "الصلاة القادمة"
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
            case .oman: return "عُمان"
            case .bahrain: return "البحرين"
            case .jordan: return "الأردن"
            case .morocco: return "المغرب"
            case .algeria: return "الجزائر"
            case .malaysia: return "ماليزيا"
            case .palestine: return "فلسطين"
            case .lebanon: return "لبنان"
            case .libya: return "ليبيا"
            case .tunisia: return "تونس"
            case .indonesia: return "إندونيسيا"
            case .europe: return "أوروبا"
            case .france: return "فرنسا"
            case .australia: return "أستراليا"
            case .newZealand: return "نيوزيلندا"
            }
        }
    }

    enum Notify {
        /// `city`: the place whose time it is, for someone who has travelled and not changed it yet.
        static func prayer(_ slot: PrayerSlot, in city: String? = nil) -> String {
            "حان وقت صلاة \(Prayer.name(slot))" + (city.map { " في \($0)" } ?? "")
        }
        static func prayerWithPages(_ slot: PrayerSlot, in city: String? = nil, pages: Int) -> String {
            "\(prayer(slot, in: city))، وبعدها \(Common.pages(pages)) للقراءة"
        }
        /// The button on a prayer's reminder.
        static let logPrayer = "تسجيل الصلاة"
        static let wirdTitle = "صفحات اليوم بانتظارك"
        static let wirdBody = "قراءة هادئة قبل النوم، ليكون ختام يومك بالقرآن."
        static func runEnds(_ days: Int) -> String { "مواظبة \(Common.ofDays(days)) تنتهي الليلة" }
        static let runEndsBody = "صفحات اليوم تُبقيها مضيئة."
        /// The evening before Ramadan, for a khatmah that begins with it. No date: the moon may be seen a day either way.
        static let ramadanEveTitle = "رمضان على الأبواب"
        static let ramadanEveBody = "وختمتك جاهزة لتبدأ معه."
        /// After the last planned prayer reminder (iOS holds only so many): one tap carries them on.
        static let reopenBody = "يكفي فتح التطبيق ليستمرّ التذكير بالصلوات."
        /// The same after a week of reading reminders, with the prayers' off.
        static let reopenReadingBody = "يكفي فتح التطبيق ليستمرّ التذكير بالقراءة."
    }

    enum Paywall {
        static let title = "ختمة البيت بلس"
        /// The yearly plan against twelve months, rounded down.
        static func saving(_ percent: Int) -> String { "توفير \(percent.ar)٪" }
        static let headline = "لتكتمل ختمتك"
        // The second page: how it goes from here.
        static func freeFor(_ length: String) -> String { "\(length) مجانًا" }
        static let nothingToday = "لا يُخصم شيء اليوم"
        static let allFromToday = "بلس كاملًا من اليوم"
        static let today = "اليوم"
        static func after(_ days: Int) -> String { "بعد \(Common.ofDays(days))" }
        static let opens = "يُفعَّل بلس كاملًا"
        static func opensAndCharges(_ price: String) -> String { "يُفعَّل بلس كاملًا، ويُخصم \(Common.unbroken(price))" }
        static let reminds = "نذكّرك بقرب نهاية التجربة"
        static let lastToCancel = "آخر موعد للإلغاء دون خصم"
        static let begins = "يبدأ الاشتراك، إلا إذا أُلغي قبل ذلك"
        static let everyYear = "كل سنة"
        static let renews = "يتجدّد الاشتراك حتى يُلغى"
        static let anyTime = "في أي وقت"
        static let cancels = "الإلغاء من إعدادات حساب Apple"
        static let apps = "قفل بلا حدود"
        static let appsAbout = "لأي عدد من التطبيقات"
        static let forecast = "موعد ختمتك"
        static let forecastAbout = "حسب وتيرة قراءتك"
        static let rhythm = "أكثر أيامك مواظبة"
        static let rhythmAbout = "من بين أيام الأسبوع"
        static let year = "سنتك كاملة"
        static let yearAbout = "شهرًا بشهر"
        static let houses = "١٠ بيوت"
        static let housesAbout = "للأهل والأصحاب"
        static let plusShort = "بلس"
        static let yearly = "سنوي"
        static let monthly = "شهري"
        static let everyMonth = "كل شهر"
        static let seeOptions = "خيارات بلس"
        static func trialWeeks(_ n: Int) -> String { Common.counted(n, one: "أسبوع واحد", two: "أسبوعان", plural: "أسابيع", singular: "أسبوع", countedSingular: "أسبوعًا") }
        static func trialMonths(_ n: Int) -> String { Common.counted(n, one: "شهر واحد", two: "شهران", plural: "أشهر", singular: "شهر", countedSingular: "شهرًا") }
        static func trialYears(_ n: Int) -> String { Common.counted(n, one: "سنة واحدة", two: "سنتان", plural: "سنوات", singular: "سنة") }
        static let storeUnavailable = "تعذّر الوصول إلى App Store"
        static let loading = "جارٍ تحميل الأسعار…"
        static let yearlyPeriod = "في السنة"
        static let monthlyPeriod = "في الشهر"
        // The amount, its currency and its period stay together: at large text «ثم ٩٩» ended a line with «ر.س سنويًا»
        // lost under the fade.
        static func monthlyEquivalent(_ price: String) -> String { "أي \(Common.unbroken(price)) في الشهر" }
        static let ctaTrial = "بدء التجربة المجانية"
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
        static let restored = "عاد بلس إلى هذا الجوال."
        /// A parent's approval, or the bank's.
        static let waitingApproval = "الطلب بانتظار الموافقة. يُفعَّل بلس فور وصولها."
        static let purchaseFailed = "لم يكتمل الطلب. يمكن المحاولة مرة أخرى."
        static let notAllowed = "المشتريات غير مسموح بها على هذا الجوال."
        static let unverified = "لم نتمكّن من التحقّق من الشراء. «استعادة المشتريات» تعيد التحقّق منه."
        static let terms = "الشروط"
        static let privacy = "الخصوصية"
        static let cantAfford = "لا أستطيع الدفع الآن"
        static let cantAffordTitle = "بلس مجانًا لك"
        static let cantAffordBody = "إن كان الاشتراك صعبًا الآن، فبلس مجاني على هذا الجوال، بلا دفع ولا موعد انتهاء. لا نسأل عن السبب ولا نطلب إثباتًا."
        static let cantAffordButton = "تفعيل بلس مجانًا"
        static let cantAffordThanks = "تمّ التفعيل. نسأل الله أن ينفع به."
        /// Under it, for whoever has an older subscription whose payment failed.
        static let stillCharging = "بقي اشتراك سابق لم يكتمل دفعه، وقد يحاول App Store خصمه من جديد. يمكن إلغاؤه من «إدارة الاشتراك» في الإعدادات."
    }

    enum Settings {
        static let title = "الإعدادات"
        static let remindersTitle = "التذكير"
        static let calculation = "حساب المواقيت"
        static let appearance = "المظهر"
        static let pagesPerPrayer = "صفحات كل صلاة"
        static let face = "صورتك"
        static let faceHint = "تظهر لك ولأهل بيتك."
        static let noAdjustment = "بلا تعديل"
        /// In words: beside an Arabic numeral «+» and «−» can stand on either side of it.
        static func hijriShift(_ days: Int) -> String {
            days == 0 ? noAdjustment : "\(days > 0 ? "بزيادة" : "بإنقاص") \(Common.ofDays(abs(days)))"
        }
        static let manageSubscription = "إدارة الاشتراك"
        static func khatmahCount(_ n: Int) -> String {
            Common.counted(n, one: "ختمة واحدة", two: "ختمتان", plural: "ختمات", singular: "ختمة")
        }
        static func khatmahsUntil(_ n: Int, day: Int, month: String) -> String { "\(khatmahCount(n)) حتى \(day.ar) \(month)" }
        static func warmUpThen(pages: Int, khatmahs n: Int) -> String {
            "\(Common.pages(pages)) يوميًا حتى رمضان، ثم \(khatmahCount(n))"
        }
        static let yourData = "بياناتك"
        /// Says what really goes to the server: the house and today's pages and goal, which the family sees.
        static let yourDataHint = "سجلّ القراءة والإعدادات على الجوال. بيانات البيت وتقدّم اليوم على الخادم."
        static let deleteData = "حذف بياناتي من الخادم"
        static let deleteDataHint = "يشمل مغادرة كل البيوت."
        static let deleteConfirmTitle = "حذف البيانات من الخادم؟"
        static let deleteConfirmBody = "يُحذف اسمك وصورتك وتقدّمك من كل البيوت، وتعود أجزاؤك إلى بقية أهلها، ويُحذف حسابك على الخادم. الحذف نهائي، ويبقى سجلّ القراءة على جوالك. ولا يُلغي الحذفُ اشتراك بلس، فإلغاؤه من «\(manageSubscription)»."
        static let deleteConfirm = "حذف"
        static let deleted = "حُذفت البيانات من الخادم."
        /// The server had already ended this phone's session, so it couldn't be asked to delete.
        static let deletedOnPhone = "حُذفت بيانات البيت من هذا الجوال، وتعذّر حذفها من الخادم لانتهاء اتصاله به. قد يبقى اسمك في البيوت حتى يزيله أصحابها. للحذف من الخادم يمكن مراسلتنا: \(contactAddress)"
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
        static let locationChanged = "تغيّرت المنطقة الزمنية. يمكن تحديث المدينة من الإعدادات."
        static let locating = "جارٍ تحديد الموقع…"
        static let reminders = "تذكير بالصلوات"
        static let readingReminders = "تذكير بالقراءة"
        static let readingRemindersHint = "مع التذكير بالصلوات، ومساءً إن بقيت صفحات"
        static let trialReminder = "تذكير قبل نهاية التجربة بيومين"
        static let notificationSettings = "السماح بالإشعارات من إعدادات الجوال"
        static let split = "تقسيم الصفحات على الصلوات"
        static let followSky = "مشهد الرئيسية حسب مواقيت الصلاة"
        static let followSkyHint = "يصبح المشهد ليليًا بعد المغرب."
        static let wird = "القراءة"
        static let goal = "الهدف"
        /// The goal editor's section of khatmah goals.
        static let goalRamadan = "رمضان"
        static let ramadanReplacesPlan = "تحلّ الخطة الجديدة محلّ الخطة الحالية في أول يوم من رمضان، وتبدأ من الفاتحة."
        static let resetTime = "يبدأ اليوم الجديد"
        static let resetAfterFajr = "بعد الفجر"
        static let resetMidnight = "منتصف الليل"
        static let pauseToday = "استراحة اليوم"
        /// What pausing today really does: no reading due, the lock opens if it is on, and the streak carries on. Only
        /// a khatmah with days still ahead spreads today's pages; on its last day or after it, the pages simply wait.
        enum PauseEffect { case spreads, waits, rest }
        static func pauseHint(pause: PauseEffect, lock: String?) -> String {
            var parts: [String]
            switch pause {
            case .spreads: parts = ["تتوزّع صفحات اليوم على بقية الختمة"]
            case .waits: parts = ["تُؤجَّل صفحات اليوم"]
            case .rest: parts = ["لا قراءة مطلوبة اليوم"]
            }
            if let lock { parts.append(lock) }
            parts.append("ولا تنقطع مواظبتك")
            return parts.joined(separator: "، ") + "."
        }
        /// Handed to `pauseHint` by the settings, so an app without the lock doesn't hold the words.
        static let lockOpens = "ويُفتح القفل"
        static let lock = "القفل"
        static let subscription = "الاشتراك"
        static let about = "عن التطبيق"
        static let contact = "تواصل معنا"
        static let contactHint = "سؤال أو مشكلة أو بلاغ"
        static let contactAddress = "hi@solry.me"
        static let contactSubject = "رسالة من «ختمة البيت»"
        /// Under a line at the foot of every email to us. (New: proofread, as the three after it.)
        static func versions(app: String, iOS: String) -> [String] { ["إصدار التطبيق: \(app)", "إصدار iOS: \(iOS)"] }
        /// Under the address, where the phone has no mail app set up.
        static let contactByAddress = "يمكن مراسلتنا على هذا العنوان من أي تطبيق بريد."
        static let copyAddress = "نسخ العنوان"
        static let openMail = "فتح تطبيق البريد"
        static let tanzilCredit = "نصّ القرآن: مشروع تنزيل — tanzil.net (رخصة CC BY 3.0). يُعرض كما هو دون أي تعديل."
        static let fontCredit = "خط المصحف: Amiri Quran (رخصة OFL)."
        static let prayerCredit = "مواقيت الصلاة: Adhan (رخصة MIT)."
    }

    enum Lock {
        static let shortTitle = "فتح مؤقت"
        static func emergencyLeft(_ n: Int) -> String {
            n == 0 ? "المتبقّي اليوم: لا شيء"
                : "المتبقّي اليوم: " + Common.counted(n, one: "مرة واحدة", two: "مرتان", plural: "مرات", singular: "مرة")
        }
        // The «القفل» tab (new: proofread).
        static let tab = "القفل"
        static let title = "تطبيقاتك بعد قراءة اليوم"
        static let accessTitle = "يحتاج القفل إلى إذن من Apple"
        static let accessBody = "يعمل القفل عبر «مدة استخدام الجهاز». تطلب Apple الإذن مرتين، ولا نرى نشاطك في تطبيقاتك."
        static let accessFailed = "لم يكتمل الإذن. يمكنك المحاولة مرة أخرى من هنا."
        static let allow = "متابعة"
        static let lockedTitle = "مقفلة الآن"
        static func lockedBody(_ left: Int) -> String { "المتبقّي: \(Common.pages(left))" }
        static let openTitle = "مفتوحة"
        static let openBody = "اكتملت قراءة اليوم، تقبّل الله."
        static let noReadingBody = "لا قراءة محدّدة اليوم، والتطبيقات مفتوحة."
        static let briefTitle = "مفتوحة مؤقتًا"
        static let briefBody = "تُقفل من جديد بعد ٥ دقائق."
        static let offTitle = "القفل متوقّف"
        static let offBody = "بتفعيل القفل تبقى التطبيقات المختارة مقفلة حتى تكتمل قراءة اليوم."
        static let noAccessTitle = "يلزم إذن للقفل"
        static let noAccessBody = "التطبيقات مفتوحة. يمكن متابعة طلب إذن Apple من البطاقة أعلاه."
        static let noAppsTitle = "لم تُختَر تطبيقات"
        static let noAppsBody = "التطبيقات مفتوحة. يبدأ القفل باختيار التطبيقات من البطاقة أدناه."
        static let eidTitle = "مفتوحة في أيام العيد"
        static let eidBody = "عيدكم مبارك. يعود القفل بعد العيد، والقراءة تُحسب كالمعتاد."
        static let pausedTitle = "القفل متوقّف اليوم"
        static let pausedBody = "التطبيقات مفتوحة اليوم، ويعود القفل مع يوم القراءة الجديد."
        /// Resuming brings back today's pages as well as the lock, so it says both.
        static let resumeToday = "استئناف القراءة والقفل"
        static let prayerTitle = "مقفلة لوقفة الصلاة"
        static let prayerBody = "تبقى التطبيقات مقفلة حتى نهاية الوقفة، ولو اكتملت قراءة اليوم."
        static let selectionTooLarge = "الحدّ المجاني ٣ اختيارات. يمكن تقليل العدد أو المتابعة دون القفل."
        static let selectionEmpty = "لم تُختَر تطبيقات بعد. يمكن إعادة المحاولة أو المتابعة دون القفل."
        static let appsTitle = "التطبيقات المختارة"
        static let callsNote = "المكالمات لا تُقفل أبدًا."
        static func chosen(_ n: Int) -> String { "المختارة: \(n.ar)" }
        static let chooseApps = "اختيار التطبيقات"
        static let changeApps = "تعديل الاختيار"
        static func freeLimit(_ n: Int) -> String { "حتى \(Common.counted(n, one: "تطبيق واحد", two: "تطبيقين", plural: "تطبيقات", singular: "تطبيق", countedSingular: "تطبيقًا")) مجانًا، وبلا حدّ مع بلس." }
        static let shortButton = "فتح لمدة ٥ دقائق"
        /// The same button beside «فتح مؤقت», which already says what it does.
        static let shortMinutes = "٥ دقائق"
        static let enableTitle = "قفل التطبيقات"
        static let enableBody = "يعود القفل مع بداية كل يوم قراءة."
        static let turnOn = "تفعيل القفل"
        static let privacy = "قائمة التطبيقات تبقى على جوالك ولا تصلنا."
        // Onboarding step.
        static let stepTitle = "تطبيقاتك تنتظر إتمام قراءتك"
        static let stepSubtitle = "تبقى تطبيقاتك المُلهية المختارة مقفلة كل يوم حتى تكتمل قراءتك."
        static let stepPoints = ["التطبيقات المختارة فقط", "المكالمات لا تُقفل أبدًا", "فتح مؤقت لمدة ٥ دقائق عند الحاجة", "اختيار التطبيقات يبقى على جوالك"]
        static let stepNote = "تطلب Apple الإذن مرتين، ثم يأتي اختيار التطبيقات."
        static let stepPrimary = "تفعيل القفل"
    }
}

// MARK: Onboarding v2 (after studying Sukoon's flow; see design/research/sukoon-onboarding.md)

extension Copy.Common {
    static let underAMinute = "أقلّ من دقيقة"
    /// Follows «بعد» in the prayer strip. Full units wrap in its flexible section header.
    static func countdown(hours h: Int, minutes m: Int) -> String {
        // The last minute: never «بعد ٠ دقيقة».
        if h == 0, m == 0 { return underAMinute }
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

    static let youTitle = "أيّ صورة تشبهك؟"
    static let youSubtitle = "تظهر لك ولأهل بيتك، ويمكن تغييرها من الإعدادات."
    static let whoTitle = "لمن هذه الخطة؟"
    static let whoSubtitle = "نُعِدّ لك خطة مناسبة، ويمكنك تغييرها لاحقًا."
    static let whoMe = "لي"
    static let whoMeLine = "قراءة يومية تناسب وقتك، وتذكير بالصلوات."
    static let whoFamily = "لي ولأهلي"
    /// «ختمة البيت» is the app's name; the house's khatmah is «الختمة المشتركة» everywhere.
    static let whoFamilyLine = "ختمة واحدة، تتوزّع أجزاؤها الثلاثون بينكم."

    static let nameTitle = "بماذا نناديك؟"
    static let nameSubtitle = "الاسم الأول يكفي."
    static let namePlaceholder = "اسمك"
    static let namePrivacy = "يبقى اسمك على جوالك، ولا يراه إلا أهل البيت عند الانضمام إليه."

    /// "in N days" with the genitive dual: في يوم واحد / في يومين / في ٥ أيام.
    static func inDays(_ days: Int) -> String {
        switch days {
        case 1: return "يوم واحد"
        case 2: return "يومين"
        default: return Copy.Common.days(days)
        }
    }

    static let planRamadanNote = "وقبل رمضان: ٥ صفحات في اليوم للتهيئة."

    static let tryTitle = "سحبة جانبية بعد كل آية"
    /// The same for VoiceOver, whose own gesture that swipe is.
    static let tryTitleSpoken = "تسجيل كل آية بعد قراءتها"
    static let tryDone = "تمّت سورة العصر"

    static let notifyNoAds = "لا نرسل عروضًا ولا إعلانات، ولا نستخدم بياناتك لتتبّعك."
    /// The time on the newest of the two sample notifications, as iOS shows it.
    static let notifyPreviewNow = "الآن"
    /// VoiceOver: the drawn lock screen is an example, not reminders that have come.
    static let notifyPreview = "مثال على شاشة القفل"
}

extension Copy.Notify {
    static let trialTitle = "بقي يومان على نهاية تجربة بلس"
    /// True as well for whoever has cancelled in iOS's settings without opening the app since.
    static let trialBody = "يبدأ الاشتراك بعدها، إلا إذا أُلغي من إعدادات حساب Apple قبل نهاية التجربة بما لا يقلّ عن ٢٤ ساعة."
}
