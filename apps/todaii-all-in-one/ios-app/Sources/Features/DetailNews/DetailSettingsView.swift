import UIKit

// Port of DetailSettingsView across EasyJapaneseNews / EasyChineseNews / EasyEnglishNews
final class DetailSettingsView: UIViewController {
    private let fontSlider = UISlider()
    private let fontValueLabel = UILabel()
    private let furiganaSwitch = UISwitch()
    private let underlineSwitch = UISwitch()
    private let nightSwitch = UISwitch()
    private let langSegment = UISegmentedControl(items: ["VI", "EN", "JA", "ZH", "KO"])
    private let langCodes = ["vi", "en", "ja", "zh-CN", "ko"]
    private let track: TodaiiTrack
    var onSettingsUpdated: (() -> Void)?

    init(track: TodaiiTrack) {
        self.track = track
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Reader Settings"
        view.backgroundColor = MyThemes.shared.backgroundColor
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(doneTapped))

        let prefs = MyUserDefault.shared
        fontSlider.minimumValue = 13
        fontSlider.maximumValue = 28
        fontSlider.value = Float(prefs.fontSize)
        fontSlider.addTarget(self, action: #selector(fontChanged), for: .valueChanged)

        fontValueLabel.text = "\(Int(prefs.fontSize)) pt"
        fontValueLabel.font = .systemFont(ofSize: 14, weight: .bold)
        fontValueLabel.textColor = MyThemes.shared.textColor
        fontValueLabel.setContentHuggingPriority(.required, for: .horizontal)
        fontValueLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        furiganaSwitch.isOn = prefs.showFurigana
        furiganaSwitch.addTarget(self, action: #selector(toggleFurigana), for: .valueChanged)

        underlineSwitch.isOn = prefs.showUnderlines
        underlineSwitch.addTarget(self, action: #selector(underlineSwitchChanged), for: .valueChanged)

        nightSwitch.isOn = MyThemes.shared.isDark(for: traitCollection)
        nightSwitch.addTarget(self, action: #selector(toggleNight), for: .valueChanged)

        let currentLang = prefs.userLanguage
        langSegment.selectedSegmentIndex = langCodes.firstIndex(of: currentLang) ?? 0
        langSegment.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
        langSegment.addTarget(self, action: #selector(langChanged), for: .valueChanged)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        stack.addArrangedSubview(makeRow(title: "Font Size", accessory: fontValueLabel))
        stack.addArrangedSubview(fontSlider)
        stack.addArrangedSubview(makeRow(title: "Show \(track.phoneticToggleTitle)", accessory: furiganaSwitch))
        stack.addArrangedSubview(makeRow(title: "Level Underlines", accessory: underlineSwitch))
        stack.addArrangedSubview(makeRow(title: "OLED Night Mode", accessory: nightSwitch))
        stack.addArrangedSubview(makeRow(title: "Translate Language", accessory: langSegment))

        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20)
        ])
    }

    private func makeRow(title: String, accessory: UIView) -> UIView {
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.textColor = MyThemes.shared.textColor
        label.numberOfLines = 1
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.85
        let row = UIStackView(arrangedSubviews: [label, accessory])
        row.alignment = .center
        row.spacing = 12
        row.distribution = .equalSpacing
        return row
    }

    @objc private func fontChanged() {
        MyUserDefault.shared.fontSize = Double(Int(fontSlider.value))
        fontValueLabel.text = "\(Int(fontSlider.value)) pt"
        onSettingsUpdated?()
    }

    @objc private func toggleFurigana() {
        MyUserDefault.shared.showFurigana = furiganaSwitch.isOn
        onSettingsUpdated?()
    }

    @objc private func underlineSwitchChanged() {
        MyUserDefault.shared.showUnderlines = underlineSwitch.isOn
        onSettingsUpdated?()
    }

    @objc private func toggleNight() {
        MyUserDefault.shared.isNightMode = nightSwitch.isOn
        MyThemes.shared.applyWindowInterfaceStyle()
        view.backgroundColor = MyThemes.shared.backgroundColor
        onSettingsUpdated?()
    }

    @objc private func langChanged() {
        let idx = langSegment.selectedSegmentIndex
        if idx >= 0 && idx < langCodes.count {
            MyUserDefault.shared.userLanguage = langCodes[idx]
            onSettingsUpdated?()
        }
    }

    @objc private func doneTapped() { dismiss(animated: true) }
}
