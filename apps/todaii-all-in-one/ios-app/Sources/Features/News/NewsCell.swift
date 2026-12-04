import UIKit

// Port of EasyJapaneseNews / EasyChineseNews NewsCell
final class NewsCell: UITableViewCell {
    private let card = UIView()
    private let thumbView = UIImageView()
    private let titleLabel = UILabel()
    private let descLabel = UILabel()
    private let metaLabel = UILabel()
    private let levelBadge = TagColorView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        card.layer.cornerRadius = TodaiiMetrics.cardCornerRadius
        card.layer.borderWidth = 1
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        thumbView.contentMode = .scaleAspectFill
        thumbView.clipsToBounds = true
        thumbView.layer.cornerRadius = 10
        thumbView.backgroundColor = UIColor.systemGray5
        thumbView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.numberOfLines = 2
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        descLabel.numberOfLines = 2
        descLabel.lineBreakMode = .byTruncatingTail
        descLabel.translatesAutoresizingMaskIntoConstraints = false
        metaLabel.numberOfLines = 1
        metaLabel.lineBreakMode = .byTruncatingTail
        metaLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        metaLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        metaLabel.translatesAutoresizingMaskIntoConstraints = false
        levelBadge.setContentHuggingPriority(.required, for: .horizontal)
        levelBadge.setContentCompressionResistancePriority(.required, for: .horizontal)
        levelBadge.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(thumbView)
        card.addSubview(titleLabel)
        card.addSubview(descLabel)
        card.addSubview(levelBadge)
        card.addSubview(metaLabel)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: TodaiiMetrics.horizontalPadding),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -TodaiiMetrics.horizontalPadding),

            thumbView.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            thumbView.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            thumbView.widthAnchor.constraint(equalToConstant: TodaiiMetrics.newsThumbSize.width),
            thumbView.heightAnchor.constraint(equalToConstant: TodaiiMetrics.newsThumbSize.height),

            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(equalTo: thumbView.leadingAnchor, constant: -10),

            descLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            descLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            descLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),

            levelBadge.topAnchor.constraint(greaterThanOrEqualTo: descLabel.bottomAnchor, constant: 8),
            levelBadge.topAnchor.constraint(greaterThanOrEqualTo: thumbView.bottomAnchor, constant: 8),
            levelBadge.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            levelBadge.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
            levelBadge.heightAnchor.constraint(greaterThanOrEqualToConstant: 22),

            metaLabel.centerYAnchor.constraint(equalTo: levelBadge.centerYAnchor),
            metaLabel.leadingAnchor.constraint(equalTo: levelBadge.trailingAnchor, constant: 8),
            metaLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12)
        ])
    }

    func configure(with news: News, track: TodaiiTrack) {
        let themes = MyThemes.shared
        card.backgroundColor = themes.cardBackgroundColor
        card.layer.borderColor = themes.borderColor.cgColor

        titleLabel.text = news.title
        titleLabel.textColor = themes.textColor
        titleLabel.font = themes.uiFont(size: 15, weight: .semibold, track: track)

        descLabel.text = news.desc
        descLabel.textColor = themes.subtextColor
        descLabel.font = themes.uiFont(size: 13, weight: .regular, track: track)

        let badge = (news.level?.isEmpty == false) ? (news.level ?? "") : (news.isDifficult ? "Hard" : "Easy")
        levelBadge.configure(text: badge, color: TagColorView.colorForLevelBadge(badge, track: track))

        let parts = [news.sourceName, news.pubDate].compactMap { $0 }.filter { !$0.isEmpty }
        metaLabel.text = parts.isEmpty ? track.displayName : parts.joined(separator: " · ")
        metaLabel.font = .systemFont(ofSize: 11, weight: .medium)
        metaLabel.textColor = themes.subtextColor

        let placeholder = UIImage(systemName: "doc.richtext")
        ImageCacheLoader.shared.load(urlString: news.image, into: thumbView, placeholder: placeholder)
    }
}
