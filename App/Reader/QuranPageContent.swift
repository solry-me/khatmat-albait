import SwiftUI
import UIKit
import WirdCore

/// One mushaf page broken into display blocks: sura headers, basmala lines and runs of verses.
/// Text comes from Tanzil unchanged; we only add the end-of-verse sign (U+06DD + number),
/// which Amiri Quran draws as the ornamented verse marker.
struct QuranPageModel {
    enum Block: Identifiable {
        case suraHeader(SuraInfo, number: Int)
        case basmala(String, sura: Int)
        case verses([VerseRef])

        var id: String {
            switch self {
            case .suraHeader(_, let n): return "h\(n)"
            case .basmala(_, let sura): return "b\(sura)"
            case .verses(let refs): return "v\(refs.first?.description ?? "")"
            }
        }
    }

    let page: Int
    let blocks: [Block]

    init(page: Int, quran: Quran = .shared) {
        self.page = page
        var blocks: [Block] = []
        var run: [VerseRef] = []
        for ref in quran.verses(onPage: page) {
            if ref.aya == 1 {
                if !run.isEmpty { blocks.append(.verses(run)); run = [] }
                blocks.append(.suraHeader(quran.sura(ref.sura), number: ref.sura))
                if let basmala = quran.displayParts(ref).basmala { blocks.append(.basmala(basmala, sura: ref.sura)) }
            }
            run.append(ref)
        }
        if !run.isEmpty { blocks.append(.verses(run)) }
        self.blocks = blocks
    }
}

/// Verses set as in the mushaf, on a page or on a verse's own card: from edge to edge, right to left, each
/// closed by its number in the ornamented marker. Drawn by UIKit (SwiftUI's Text can't justify).
///
/// The words are laid out once. Paper and night differ only in colours that the label itself turns, so
/// changing the theme draws them again without setting a single line (it set every page in memory anew, each
/// several times over; owner, 24 Dec 2026: "changing the theme causes very high drop frames").
struct QuranVersesText: UIViewRepresentable {
    struct Setting: Equatable {
        var refs: [VerseRef]
        var size: CGFloat
        /// Short lines of large words would be torn apart by it.
        var justified: Bool { size <= 31 }
    }

    let refs: [VerseRef]
    let size: CGFloat
    let night: Bool
    var quran: Quran = .shared

    /// What the label holds and how tall it came out, so neither is worked out twice.
    final class Laid {
        var setting: Setting?
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    func makeCoordinator() -> Laid { Laid() }

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.semanticContentAttribute = .forceRightToLeft
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.isAccessibilityElement = false   // What shows it says each verse separately.
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        let style: UIUserInterfaceStyle = night ? .dark : .light
        if label.overrideUserInterfaceStyle != style { label.overrideUserInterfaceStyle = style }
        fill(label, context.coordinator)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView label: UILabel, context: Context) -> CGSize? {
        let laid = context.coordinator, width = proposal.width.map { $0.isFinite ? $0 : 360 } ?? 360
        fill(label, laid)
        if laid.width != width || laid.height == 0 {
            label.preferredMaxLayoutWidth = width
            laid.width = width
            laid.height = ceil(label.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
        }
        return CGSize(width: width, height: laid.height)
    }

    private func fill(_ label: UILabel, _ laid: Laid) {
        let setting = Setting(refs: refs, size: size)
        guard laid.setting != setting else { return }
        laid.setting = setting
        laid.height = 0
        label.attributedText = attributed()
        label.invalidateIntrinsicContentSize()
    }

    private static let ink = UIColor { $0.userInterfaceStyle == .dark ? Palette.pageNightInk : Palette.pageInk }
    private static let marker = UIColor { $0.userInterfaceStyle == .dark ? Palette.markerNight : Palette.markerPaper }

    func attributed() -> NSAttributedString {
        let font = UIFont(name: "AmiriQuran-Regular", size: size) ?? .systemFont(ofSize: size)
        let para = NSMutableParagraphStyle()
        para.alignment = Setting(refs: refs, size: size).justified ? .justified : .right
        para.baseWritingDirection = .rightToLeft
        para.lineHeightMultiple = 1.0
        para.lineSpacing = size * 0.42
        let text = NSMutableAttributedString()
        let textAttrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: Self.ink, .paragraphStyle: para]
        let markerAttrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: Self.marker, .paragraphStyle: para]
        for (i, ref) in refs.enumerated() {
            let body = Quran.heldTogether(quran.displayParts(ref).body)
            text.append(NSAttributedString(string: body + "\u{00A0}", attributes: textAttrs))
            text.append(NSAttributedString(string: "\u{06DD}" + ref.aya.ar, attributes: markerAttrs))
            if i < refs.count - 1 { text.append(NSAttributedString(string: " ", attributes: textAttrs)) }
        }
        return text
    }
}
