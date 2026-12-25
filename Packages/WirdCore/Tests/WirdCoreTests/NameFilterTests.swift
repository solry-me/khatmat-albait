import Foundation
import XCTest
@testable import WirdCore

/// The refused words themselves can't stand here (`RefusedWords`), so how they are found is tested with harmless ones.
/// The real list is put to the same code where it is kept, by `testTheListItself`.
final class NameFilterTests: XCTestCase {
    private func refuses(_ text: String, _ words: String...) -> Bool {
        NameFilter.refuses(text, hashes: Set(words.map(NameFilter.hash)))
    }

    func testHoweverItIsTyped() {
        let word = "اسيه7"
        for typed in ["آسِيَة٧", "أسـيـة7", "إسىه٧", "ٱسیة۷", "بيت آسية٧ الكبير", "«آسية٧»!", "آ\u{200F}سي\u{200D}ة٧", "ﺁﺳﻴﺔ٧"] {
            XCTAssertTrue(refuses(typed, word), typed)
        }
        for typed in ["Éclair", "ECLAIR", "e\u{301}clair", "the eclair, please", "ｅｃｌａｉｒ"] {
            XCTAssertTrue(refuses(typed, "eclair"), typed)
        }
    }

    func testOnlyWholeWords() {
        for typed in ["ثمرة", "التمر", "تمرات", "تمري", "تم ر"] { XCTAssertFalse(refuses(typed, "تمر"), typed) }
        XCTAssertFalse(refuses("eclairs", "eclair"))
        XCTAssertFalse(refuses("", "تمر"))
        XCTAssertFalse(refuses(" \n🤍 ", "تمر"))
    }

    func testWordsThatAreOnlyRefusedTogether() {
        XCTAssertTrue(refuses("يا بائع التمر", "بايع التمر"))
        XCTAssertTrue(refuses("بائع، التَّمر", "بايع التمر"))
        XCTAssertTrue(refuses("من بيت بائع تمر قديم", "بايع تمر قديم"))
        XCTAssertFalse(refuses("بائع", "بايع التمر"))
        XCTAssertFalse(refuses("بائع أجود التمر", "بايع التمر"))
        XCTAssertFalse(refuses("التمر بائع", "بايع التمر"))
    }

    /// The list is there, with the made-up word the button tests type.
    func testTheAppsOwnList() {
        XCTAssertGreaterThan(RefusedWords.hashes.count, 200)
        XCTAssertTrue(NameFilter.refuses("X7x7x7"))
        XCTAssertTrue(NameFilter.refuses("بيت x٧x٧x٧ وأهله"))
    }

    /// A house keeps only so much of what is typed: it is the part it keeps that is looked at.
    func testCutToWhatAHouseKeeps() {
        let typed = "بيت x7x7x7abc"
        XCTAssertFalse(NameFilter.refuses(typed))
        XCTAssertFalse(NameFilter.refuses(typed, cutTo: 11))
        XCTAssertTrue(NameFilter.refuses(typed, cutTo: 10), "cut there, the longer word is left the refused one")
        XCTAssertFalse(NameFilter.refuses("بيت العائلة x7x7x7", cutTo: 11), "nobody reads what is cut off")
    }

    /// Dressed up with what isn't seen, or with a colour of skin, it is the same word.
    func testNothingUnseenHidesAWord() {
        for typed in ["x7x7x7\u{3164}", "x7\u{3164}x7x7", "x7x7x7\u{1F3FD}", "x7\u{200D}x7x7"] {
            XCTAssertTrue(NameFilter.refuses(typed), "\(Array(typed.unicodeScalars))")
        }
        XCTAssertEqual(NameFilter.words(in: "\u{06C1}\u{06BE}"), NameFilter.words(in: "\u{0647}\u{0647}"))
    }

    func testANameHasSomethingInItToSee() {
        for blank in ["", "  ", "\n", "\u{200F}\u{200E}", "\u{3164}", "\u{2800}\u{2800}", "\u{064B}", "\u{200B} \u{FEFF}"] {
            XCTAssertEqual(blank.asName, "", "\(Array(blank.unicodeScalars))")
        }
        for (typed, name) in [(" أم خالد ", "أم خالد"), ("🌙", "🌙"), ("٧", "٧"), ("نورة\u{200F}", "نورة\u{200F}"), ("👨‍👩‍👧", "👨‍👩‍👧")] {
            XCTAssertEqual(typed.asName, name)
        }
    }

    // MARK: What must never be refused

    private func accepts(_ list: String, file: StaticString = #filePath, line: UInt = #line) {
        for name in list.split(whereSeparator: { "،\n".contains($0) }).map({ $0.trimmingCharacters(in: .whitespaces) }) {
            XCTAssertFalse(NameFilter.refuses(name), name, file: file, line: line)
            XCTAssertFalse(NameFilter.refuses("بيت \(name)"), name, file: file, line: line)
        }
    }

    /// Everything the demo shows (App/Debug/ScreenshotMode.swift), and the forms' own words and examples.
    func testTheDemosNames() {
        accepts("""
            عبدالله، أم خالد، أبو خالد، نورة، جدّي، جدّتي، خالد، سارة، عبد الرحمن
            عائلة أبي خالد، بيت أهل أمي، ختمة الأصدقاء، بيت الجدّة، ختمة العمل، بيت الأخوال، ختمة الجيران، بيت العمّات، ختمة الحيّ، بيت الأصهار
            ختمة لروح جدّتي رحمها الله، ختمة العائلة، بيت العائلة، لروح الوالد رحمه الله، أنت، اسمك
            """)
    }

    func testCommonNames() {
        accepts("""
            محمد، أحمد، محمود، حامد، حمد، حمدان، حميد، عبد الله، عبدالعزيز، عبد الملك، عبدالمجيد، عبد اللطيف، عبد الكريم، عبد الإله
            علي، عمر، عثمان، أبو بكر، حسن، حسين، حسان، محسن، إحسان، يوسف، يونس، يحيى، يعقوب، إسحاق، إسماعيل، إبراهيم، موسى، عيسى
            هارون، داود، سليمان، زكريا، إدريس، نوح، هود، صالح، شعيب، لوط، آدم، أيوب، إلياس، اليسع، ذو الكفل، لقمان، الخضر، عزير
            فهد، سعود، فيصل، خالد، سلطان، سلمان، نايف، بندر، تركي، مشعل، متعب، منصور، ناصر، نصر، نواف، بدر، ماجد، مساعد، مقرن، طلال
            سعد، سعيد، مسعود، سعدون، راشد، رشيد، مرشد، زايد، زيد، زياد، يزيد، حمزة، عباس، جعفر، عقيل، كاظم، رضا، مرتضى، مصطفى، مجتبى
            طارق، زاهر، زهير، زبير، الزبير، بلال، أنس، مالك، معاذ، معاوية، مروان، أسامة، حذيفة، سراقة، ثامر، تميم، جابر، جبر، جاسم، قاسم
            عادل، عامر، عمار، عمران، غانم، غازي، فارس، فراس، فواز، فوزي، فادي، فؤاد، فرحان، كريم، كمال، كنان، لؤي، ليث، ماهر، مازن، مهند
            مؤيد، مهدي، هادي، هاني، هاشم، هشام، هيثم، همام، وائل، وليد، وسام، وسيم، ياسر، ياسين، يزن، رامي، رائد، رأفت، رؤوف، رياض، ريان
            شادي، شريف، شهاب، صقر، صلاح، ضاري، ضياء، طه، ظافر، عاصم، عبيد، عتيق، عدنان، عصام، عطية، عطاي، عطا الله، علاء، غسان، قصي، قيس
            زامل، الزامل، كلبي، كليب، كلاب، كسّاب، كسار، شرم، عرفة، عرفات، عرابي، معرض، نايك، نيكولا، جحا، قحطان، بزاز، البزاز
            الطحان، الخباز، الحداد، النجار، القصاب، الجزار، الدباغ، الصباغ، اللواتي، الخوالدة، الخولي، زعبي، الزعبي، الزبن، زبيدي، الزبيدي
            فاطمة، عائشة، خديجة، مريم، زينب، رقية، أم كلثوم، حفصة، سودة، صفية، ميمونة، جويرية، هند، أسماء، آسية، هاجر، سارة، حواء، بلقيس
            نورة، نوره، نورا، نوف، نوال، منيرة، منى، مها، مي، ميساء، ميّ، لطيفة، لولوة، لمى، لمياء، لينا، ليلى، ليان، لين، هيا، هياء، هيفاء
            الجوهرة، حصة، موضي، مضاوي، العنود، البندري، شيخة، شهد، شيماء، شروق، ريم، ريما، رنا، رانيا، رهف، رغد، رؤى، روان، روضة، رباب
            خولة، خوله، دانة، دلال، دينا، ديمة، جنى، جنان، جواهر، جميلة، جمانة، حنان، حليمة، حورية، أميرة، أمل، أماني، آمال، آلاء، أروى، أفنان
            إيمان، إسراء، ابتسام، ابتهال، بدرية، بشرى، بسمة، بثينة، تهاني، تالا، سعاد، سلمى، سمر، سمية، سمر، سناء، سهام، سوسن، زهراء، زهرة
            زبيدة، زكية، عبير، عفاف، عزة، علياء، غادة، غالية، غزل، فاتن، فدوى، فرح، فريدة، كوثر، نجلاء، نجود، ندى، نسرين، نهى، هبة، هدى، هالة
            هناء، وجدان، وداد، وفاء، يسرى، ياسمين، صبا، صباح، ضحى، طيبة، ملاك، مرام، مروة، مشاعل، نادية، بنت أبيها، قمر، كنزي، كندة، طيف
            أبو فهد، أم فهد، بو محمد، أبو عبد الله، أم عبدالله، بابا، ماما، يمّه، يبه، جدو، تيتة، ستي، سيدي، خالتي، عمتي، خالو، عمو، ولد، بنت
            Mohammed، Muhammad، Ahmad، Abdullah، Khalid، Khaled، Omar، Ali، Hassan، Zaid، Zamel، Noura، Fatima، Aisha، Maryam، Kahlan
            """)
    }

    func testHousesAndDedications() {
        accepts("""
            بيت العائلة، عائلة آل الشيخ، بيت أبو فهد، بيتنا، دارنا، ديوانية الأهل، استراحة الربع، أحفاد الجد صالح، بنات عمي، عيال عمي، أولاد خالتي
            بيت أولاد الحارة، ختمة رمضان ١٤٤٨، ختمة الفجر، حلقة مسجد النور، حلقة النساء، صديقات الجامعة، زملاء العمل، أهل الخير، الصحبة الصالحة، The Al-Harbi family
            لروح أمي الغالية، عن أبي وأمي، عن جدي وجدتي وجميع موتى المسلمين، صدقة جارية عن أخي، بنية الشفاء لأختي، شكرًا لله على مولودنا الجديد
            اللهم اغفر له وارحمه، غفر الله لها وأسكنها الفردوس الأعلى، إلى معلمي الأول، لأهلنا في غزة، إلى زوجتي أم أولادي، إلى كل من له حق علينا
            المسجد الحرام، مكة بلد الله الحرام، بيت الله الحرام، بنت الشيخ، ابن الجيران، Pour ma mère، In memory of our father
            """)
    }

    /// Ordinary words, and places, that stand a letter or a dot away from an ugly one or mean something else abroad.
    func testOrdinaryWordsThatComeClose() {
        accepts("""
            بلغ السيل الزبى، زبر الحديد، زبور داود، زبيب، زبدة، من كسا مسلمًا، من كسى مسلمًا، كسوة الكعبة، كسرة خبز، عرصة الدار، عرس، معرض الكتاب
            إلى بنيك وبناتك، قواد الجيش، العير، عيرهم، اللبوة، شرح، شراب، قحط، خراسان، خريف، أخرى، طيران، طبق، النيجر، سكسونيا، سكينة
            أهل الكهف وكلبهم، حيوان أليف، بيت القطط والكلاب، ورع، شامل، أحد، أحاديث، ديوان، منيف، منير، منيع، مؤمن، الحلال والحرام
            Niger، Kos، Zeb، Nick، Scunthorpe، Essex، class، assalam، cocktail، con amor، en retard، a bite of apple، computer، Merida، Putra
            """)
    }

    /// Names and dedications are often taken from the Quran: no verse, and no name of a sura, may be refused.
    func testEveryVerseOfTheQuran() {
        let quran = Quran.shared
        for (n, sura) in quran.suras.enumerated() {
            XCTAssertFalse(NameFilter.refuses("سورة \(sura.name)"), sura.name)
            XCTAssertFalse(NameFilter.refuses(sura.tname), sura.tname)
            for aya in 1...sura.ayas {
                let verse = VerseRef(n + 1, aya)
                XCTAssertFalse(NameFilter.refuses(quran.text(verse)), "\(verse)")
            }
        }
    }

    /// Only where the list is kept: a folder with `refused` and `fine`, a word or a line of text in each row.
    func testTheListItself() throws {
        guard let folder = ProcessInfo.processInfo.environment["NAME_FILTER_LISTS"] else { throw XCTSkip("the list isn't here") }
        func rows(_ name: String) throws -> [String] {
            try String(contentsOfFile: "\(folder)/\(name)", encoding: .utf8).split(separator: "\n").map(String.init)
        }
        for word in try rows("refused") { XCTAssertTrue(NameFilter.refuses("بيت \(word) هنا"), word) }
        for text in try rows("fine") { XCTAssertFalse(NameFilter.refuses(text), text) }
    }
}
