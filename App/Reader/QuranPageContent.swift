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

struct QuranTextStyle: Equatable {
    var fontSize: CGFloat
    var ink: UIColor
    var marker: UIColor
}

/// Justified, right-to-left Quran text drawn by UIKit (SwiftUI's Text can't justify).
struct QuranVersesText: UIViewRepresentable {
    let refs: [VerseRef]
    let style: QuranTextStyle
    var quran: Quran = .shared

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.semanticContentAttribute = .forceRightToLeft
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.isAccessibilityElement = true
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        label.attributedText = attributed()
        label.invalidateIntrinsicContentSize()
        label.accessibilityLabel = refs.map { quran.displayParts($0).body }.joined(separator: " ")
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize? {
        let width = proposal.width ?? 360
        uiView.preferredMaxLayoutWidth = width
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(size.height))
    }

    private func attributed() -> NSAttributedString {
        let font = UIFont(name: "AmiriQuran-Regular", size: style.fontSize) ?? .systemFont(ofSize: style.fontSize)
        let para = NSMutableParagraphStyle()
        para.alignment = .justified
        para.baseWritingDirection = .rightToLeft
        para.lineHeightMultiple = 1.0
        para.lineSpacing = style.fontSize * 0.42
        let text = NSMutableAttributedString()
        let textAttrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: style.ink, .paragraphStyle: para]
        let markerAttrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: style.marker, .paragraphStyle: para]
        for (i, ref) in refs.enumerated() {
            let body = quran.displayParts(ref).body
            text.append(NSAttributedString(string: body + "\u{00A0}", attributes: textAttrs))
            text.append(NSAttributedString(string: "\u{06DD}" + ref.aya.ar, attributes: markerAttrs))
            if i < refs.count - 1 { text.append(NSAttributedString(string: " ", attributes: textAttrs)) }
        }
        return text
    }
}
