import UIKit

// Port of EasyJapaneseNews Features/onboarding & EasyEnglishNews OnboardingVC
final class OnboardingVC: UIViewController {
    private let tracks = TodaiiTrack.allCases

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MyThemes.shared.backgroundColor

        let titleLabel = UILabel()
        titleLabel.text = "Todaii All-in-One"
        titleLabel.font = .systemFont(ofSize: 28, weight: .bold)
        titleLabel.textColor = MyThemes.shared.textColor
        titleLabel.textAlignment = .center

        let subtitleLabel = UILabel()
        subtitleLabel.text = "Choose your starting language track.\nYou can switch anytime from the top pill across Japanese, Chinese, Korean & English."
        subtitleLabel.font = .systemFont(ofSize: 15, weight: .regular)
        subtitleLabel.textColor = MyThemes.shared.subtextColor
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false

        for tr in tracks {
            var cfg = UIButton.Configuration.filled()
            cfg.title = "\(tr.flagEmoji)  \(tr.displayName)"
            cfg.subtitle = tr.nativeSubtitle
            cfg.titleAlignment = .leading
            cfg.baseBackgroundColor = tr.tintColor.withAlphaComponent(0.14)
            cfg.baseForegroundColor = tr.tintColor
            cfg.cornerStyle = .large
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = .systemFont(ofSize: 16, weight: .bold)
                return out
            }
            cfg.subtitleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = .systemFont(ofSize: 13, weight: .medium)
                return out
            }
            let btn = UIButton(configuration: cfg, primaryAction: UIAction { [weak self] _ in
                TodaiiTrackManager.shared.currentTrack = tr
                MyUserDefault.shared.hasSeenOnboarding = true
                self?.dismiss(animated: true)
            })
            btn.contentHorizontalAlignment = .leading
            stack.addArrangedSubview(btn)
        }

        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -24)
        ])
    }
}
