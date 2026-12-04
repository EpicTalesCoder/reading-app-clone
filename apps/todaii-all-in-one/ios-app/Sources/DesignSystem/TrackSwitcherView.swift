import UIKit

// Unified 4-in-1 Track Switcher (modeled after migii-all-in-one CourseSwitcherBar, adapted for UIKit navigation bars)
final class TrackSwitcherButton: UIButton {
    var onTap: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        var config = UIButton.Configuration.filled()
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 5, leading: 9, bottom: 5, trailing: 9)
        config.imagePadding = 4
        configuration = config
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        addTarget(self, action: #selector(handleTap), for: .touchUpInside)
        refreshAppearance()
    }

    func refreshAppearance() {
        let track = TodaiiTrackManager.shared.currentTrack
        var config = configuration ?? UIButton.Configuration.filled()
        config.title = "\(track.flagEmoji) \(track.shortBadge)"
        config.baseBackgroundColor = track.tintColor.withAlphaComponent(0.14)
        config.baseForegroundColor = track.tintColor
        config.titleLineBreakMode = .byClipping
        let chevronCfg = UIImage.SymbolConfiguration(pointSize: 10, weight: .bold)
        config.image = UIImage(systemName: "chevron.down", withConfiguration: chevronCfg)
        config.imagePlacement = .trailing
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 13, weight: .bold)
            return out
        }
        configuration = config
        sizeToFit()
    }

    @objc private func handleTap() {
        onTap?()
    }
}

final class TrackHubSheetVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let tracks = TodaiiTrack.allCases

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Select Language Track"
        view.backgroundColor = MyThemes.shared.backgroundColor

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .close,
            target: self,
            action: #selector(closeTapped)
        )

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 76
        tableView.register(TrackRowCell.self, forCellReuseIdentifier: "TrackRowCell")
        view.addSubview(tableView)
        tableView.pinEdges(to: view.safeAreaLayoutGuide)
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        tracks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "TrackRowCell", for: indexPath) as! TrackRowCell
        let track = tracks[indexPath.row]
        let isActive = (track == TodaiiTrackManager.shared.currentTrack)
        let stats = Storage.shared.summaryCounts(for: track)
        cell.configure(track: track, isActive: isActive, readCount: stats.read, savedWords: stats.words)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let chosen = tracks[indexPath.row]
        TodaiiTrackManager.shared.currentTrack = chosen
        MyThemes.shared.applyWindowInterfaceStyle()
        NotificationBanner.show(title: "Switched to \(chosen.flagEmoji) \(chosen.displayName) (\(chosen.examSectionTitle))")
        dismiss(animated: true)
    }
}

private final class TrackRowCell: UITableViewCell {
    private let iconBadge = UILabel()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let statsLabel = UILabel()
    private let checkImage = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        backgroundColor = MyThemes.shared.cardBackgroundColor
        iconBadge.font = .systemFont(ofSize: 24)
        iconBadge.textAlignment = .center
        iconBadge.layer.cornerRadius = 12
        iconBadge.layer.masksToBounds = true
        iconBadge.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = .systemFont(ofSize: 16, weight: .bold)
        titleLabel.textColor = MyThemes.shared.textColor
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.font = .systemFont(ofSize: 12, weight: .medium)
        subtitleLabel.textColor = MyThemes.shared.subtextColor
        subtitleLabel.numberOfLines = 1
        subtitleLabel.lineBreakMode = .byTruncatingTail
        statsLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        statsLabel.numberOfLines = 1
        statsLabel.lineBreakMode = .byTruncatingTail

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, statsLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false

        checkImage.image = UIImage(systemName: "checkmark.circle.fill")
        checkImage.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(iconBadge)
        contentView.addSubview(stack)
        contentView.addSubview(checkImage)

        NSLayoutConstraint.activate([
            iconBadge.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            iconBadge.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            iconBadge.widthAnchor.constraint(equalToConstant: 44),
            iconBadge.heightAnchor.constraint(equalToConstant: 44),

            stack.leadingAnchor.constraint(equalTo: iconBadge.trailingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: checkImage.leadingAnchor, constant: -10),
            stack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            checkImage.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            checkImage.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            checkImage.widthAnchor.constraint(equalToConstant: 24),
            checkImage.heightAnchor.constraint(equalToConstant: 24)
        ])
    }

    func configure(track: TodaiiTrack, isActive: Bool, readCount: Int, savedWords: Int) {
        iconBadge.text = track.flagEmoji
        iconBadge.backgroundColor = track.tintColor.withAlphaComponent(0.15)
        titleLabel.text = track.displayName
        subtitleLabel.text = track.nativeSubtitle
        statsLabel.text = "\(readCount) read · \(savedWords) saved words"
        statsLabel.textColor = track.tintColor
        checkImage.isHidden = !isActive
        checkImage.tintColor = track.tintColor
    }
}
