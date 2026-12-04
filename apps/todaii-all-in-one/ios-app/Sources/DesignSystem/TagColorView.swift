import UIKit

// Evidence: news.html CSS classes across Japanese (jlpt-n5..n1), Chinese (hsk-1..6), Korean (topik-1..2), English (toeic/ielts)
final class TagColorView: UILabel {
    private let edgeInsets = UIEdgeInsets(top: 3, left: 8, bottom: 3, right: 8)

    override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        font = .systemFont(ofSize: 11, weight: .bold)
        textAlignment = .center
        numberOfLines = 1
        lineBreakMode = .byClipping
        layer.cornerRadius = 6
        layer.masksToBounds = true
        textColor = .white
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: edgeInsets))
    }

    override var intrinsicContentSize: CGSize {
        let base = super.intrinsicContentSize
        return CGSize(
            width: ceil(base.width + edgeInsets.left + edgeInsets.right),
            height: max(20, ceil(base.height + edgeInsets.top + edgeInsets.bottom))
        )
    }

    func configure(text: String, color: UIColor) {
        self.text = text
        self.backgroundColor = color
        invalidateIntrinsicContentSize()
    }

    func configureDifficulty(isDifficult: Bool, track: TodaiiTrack) {
        let label = isDifficult ? "Hard" : "Easy"
        let color = isDifficult ? UIColor.todaiiHex("#E53935") : track.tintColor
        configure(text: label, color: color)
    }

    static func colorForLevelBadge(_ level: String, track: TodaiiTrack) -> UIColor {
        let upper = level.uppercased()
        switch track {
        case .japanese:
            if upper.contains("N5") { return UIColor.todaiiHex("#2F8963") }
            if upper.contains("N4") { return UIColor.todaiiHex("#1890FF") }
            if upper.contains("N3") { return UIColor.todaiiHex("#7550B9") }
            if upper.contains("N2") { return UIColor.todaiiHex("#D97706") }
            if upper.contains("N1") { return UIColor.todaiiHex("#FF4D4F") }
            return track.tintColor
        case .chinese:
            if upper.contains("1") { return UIColor.todaiiHex("#9333EA") }
            if upper.contains("2") { return UIColor.todaiiHex("#3B82F6") }
            if upper.contains("3") { return UIColor.todaiiHex("#D97706") }
            if upper.contains("4") { return UIColor.todaiiHex("#10B981") }
            if upper.contains("5") { return UIColor.todaiiHex("#EC4899") }
            if upper.contains("6") { return UIColor.todaiiHex("#E74C3C") }
            return track.tintColor
        case .korean:
            return (upper.contains("II") || upper.contains("2")) ? UIColor.todaiiHex("#1973E8") : UIColor.todaiiHex("#2ECC71")
        case .english:
            if upper.contains("C2") || upper.contains("C1") { return UIColor.todaiiHex("#7550B9") }
            if upper.contains("B2") { return UIColor.todaiiHex("#387EF5") }
            return UIColor.todaiiHex("#10B981")
        }
    }
}
