import UIKit

// Port of EasyJapaneseNews Features/MyReading (unlocked cleanly across all 4 tracks)
final class MyReadingVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let titleField = UITextField()
    private let textView = UITextView()
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var savedItems: [MyReadingItem] = []
    private let track: TodaiiTrack

    init(track: TodaiiTrack) {
        self.track = track
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "My Reading (\(track.displayName))"
        view.backgroundColor = MyThemes.shared.backgroundColor

        titleField.placeholder = "Passage title..."
        titleField.borderStyle = .roundedRect
        titleField.backgroundColor = MyThemes.shared.cardBackgroundColor
        titleField.textColor = MyThemes.shared.textColor
        titleField.translatesAutoresizingMaskIntoConstraints = false

        textView.font = MyThemes.shared.uiFont(size: 15, track: track)
        textView.backgroundColor = MyThemes.shared.cardBackgroundColor
        textView.textColor = MyThemes.shared.textColor
        textView.layer.cornerRadius = 10
        textView.layer.borderWidth = 1
        textView.layer.borderColor = MyThemes.shared.borderColor.cgColor
        textView.text = OfflineLookupCoordinator.shared.fallbackNews(for: track, isDifficult: false).first?.desc ?? ""
        textView.translatesAutoresizingMaskIntoConstraints = false

        var cfg = UIButton.Configuration.filled()
        cfg.title = "Save & Open in Reader"
        cfg.baseBackgroundColor = track.tintColor
        cfg.cornerStyle = .medium
        let analyzeBtn = UIButton(configuration: cfg, primaryAction: UIAction { [weak self] _ in
            self?.saveAndOpen()
        })
        analyzeBtn.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(titleField)
        view.addSubview(textView)
        view.addSubview(analyzeBtn)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            titleField.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            titleField.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            titleField.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            titleField.heightAnchor.constraint(equalToConstant: 40),

            textView.topAnchor.constraint(equalTo: titleField.bottomAnchor, constant: 10),
            textView.leadingAnchor.constraint(equalTo: titleField.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: titleField.trailingAnchor),
            textView.heightAnchor.constraint(equalToConstant: 140),

            analyzeBtn.topAnchor.constraint(equalTo: textView.bottomAnchor, constant: 10),
            analyzeBtn.leadingAnchor.constraint(equalTo: titleField.leadingAnchor),
            analyzeBtn.trailingAnchor.constraint(equalTo: titleField.trailingAnchor),
            analyzeBtn.heightAnchor.constraint(equalToConstant: 44),

            tableView.topAnchor.constraint(equalTo: analyzeBtn.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        reloadList()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            view.backgroundColor = MyThemes.shared.backgroundColor
            titleField.backgroundColor = MyThemes.shared.cardBackgroundColor
            titleField.textColor = MyThemes.shared.textColor
            textView.backgroundColor = MyThemes.shared.cardBackgroundColor
            textView.textColor = MyThemes.shared.textColor
            textView.layer.borderColor = MyThemes.shared.borderColor.resolvedColor(with: traitCollection).cgColor
            tableView.reloadData()
        }
    }

    private func reloadList() {
        savedItems = Storage.shared.customReadings(for: track)
        tableView.reloadData()
    }

    private func saveAndOpen() {
        let body = textView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else {
            NotificationBanner.show(title: "Paste text before opening", in: self, isError: true)
            return
        }
        let item = Storage.shared.saveCustomReading(title: titleField.text ?? "", bodyText: body, track: track)
        reloadList()
        let news = News(id: item.id, title: item.title, desc: item.bodyText, sourceName: "My Reading", level: track.shortBadge)
        let detail = DetailNewsVC(news: news, track: track)
        navigationController?.pushViewController(detail, animated: true)
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        savedItems.isEmpty ? nil : "Saved Custom Passages"
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { savedItems.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "MyReadingCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "MyReadingCell")
        let item = savedItems[indexPath.row]
        cell.textLabel?.text = item.title
        cell.textLabel?.textColor = MyThemes.shared.textColor
        cell.detailTextLabel?.text = item.bodyText
        cell.detailTextLabel?.textColor = MyThemes.shared.subtextColor
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = savedItems[indexPath.row]
        let news = News(id: item.id, title: item.title, desc: item.bodyText, sourceName: "My Reading", level: track.shortBadge)
        navigationController?.pushViewController(DetailNewsVC(news: news, track: track), animated: true)
    }
}
