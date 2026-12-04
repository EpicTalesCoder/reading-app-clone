import UIKit

// Port of EasyJapaneseNews Features/notebook/{NotebookVC, FlashcardNewVC} & EasyEnglishNews NoteVC
final class NotebookVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let scopeSegment = UISegmentedControl(items: ["Current Track", "All 4 Tracks"])
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var words: [SavedWordRecord] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Notebooks"
        view.backgroundColor = MyThemes.shared.backgroundColor

        let flashcardsItem = UIBarButtonItem(image: UIImage(systemName: "rectangle.stack"), style: .plain, target: self, action: #selector(openFlashcards))
        let gamesItem = UIBarButtonItem(image: UIImage(systemName: "gamecontroller"), style: .plain, target: self, action: #selector(openGames))
        let addItem = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addWordTapped))
        navigationItem.rightBarButtonItems = [addItem, gamesItem, flashcardsItem]

        scopeSegment.selectedSegmentIndex = 0
        scopeSegment.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 13, weight: .semibold)], for: .normal)
        scopeSegment.addTarget(self, action: #selector(scopeChanged), for: .valueChanged)
        scopeSegment.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(scopeSegment)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            scopeSegment.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            scopeSegment.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            scopeSegment.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),

            tableView.topAnchor.constraint(equalTo: scopeSegment.bottomAnchor, constant: 6),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        reloadWords()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadWords()
    }

    @objc private func scopeChanged() { reloadWords() }

    private func reloadWords() {
        let trackFilter: TodaiiTrack? = scopeSegment.selectedSegmentIndex == 0 ? TodaiiTrackManager.shared.currentTrack : nil
        words = Storage.shared.savedWords(for: trackFilter)
        tableView.reloadData()
    }

    @objc private func addWordTapped() {
        let track = TodaiiTrackManager.shared.currentTrack
        let alert = UIAlertController(title: "Add Word (\(track.displayName))", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Word" }
        alert.addTextField { $0.placeholder = "Phonetic / Reading" }
        alert.addTextField { $0.placeholder = "Meaning" }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            let w = alert.textFields?[0].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let p = alert.textFields?[1].text ?? ""
            let m = alert.textFields?[2].text ?? ""
            guard !w.isEmpty else { return }
            Storage.shared.saveWord(UnifiedDictEntry(word: w, phonetic: p, mean: m, track: track))
            self?.reloadWords()
        })
        present(alert, animated: true)
    }

    @objc private func openFlashcards() {
        let list = activeDeckWords()
        navigationController?.pushViewController(FlashcardNewVC(words: list), animated: true)
    }

    @objc private func openGames() {
        let list = activeDeckWords()
        navigationController?.pushViewController(VocabGamesVC(words: list, track: TodaiiTrackManager.shared.currentTrack), animated: true)
    }

    private func activeDeckWords() -> [SavedWordRecord] {
        if !words.isEmpty { return words }
        let track = TodaiiTrackManager.shared.currentTrack
        return [
            SavedWordRecord(word: track == .japanese ? "太陽" : (track == .chinese ? "科技" : (track == .korean ? "도서관" : "resilient")), phonetic: "", mean: "Core Reading Word", note: "", category: "General", level: track.shortBadge, track: track, date: Date()),
            SavedWordRecord(word: track == .japanese ? "環境" : (track == .chinese ? "阅读" : (track == .korean ? "시간" : "sustainable")), phonetic: "", mean: "Topic Essential", note: "", category: "General", level: track.shortBadge, track: track, date: Date()),
            SavedWordRecord(word: track == .japanese ? "社会" : (track == .chinese ? "发展" : (track == .korean ? "문화" : "collaborate")), phonetic: "", mean: "High-Frequency News Term", note: "", category: "General", level: track.shortBadge, track: track, date: Date())
        ]
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        max(1, words.count)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "NoteCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "NoteCell")
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.textLabel?.textColor = MyThemes.shared.textColor
        cell.textLabel?.numberOfLines = 1
        cell.textLabel?.lineBreakMode = .byTruncatingTail
        cell.detailTextLabel?.textColor = MyThemes.shared.subtextColor
        cell.detailTextLabel?.numberOfLines = 2
        cell.detailTextLabel?.lineBreakMode = .byTruncatingTail
        if words.isEmpty {
            cell.textLabel?.text = "No saved words yet"
            cell.detailTextLabel?.text = "Tap any word in News or Dictionary to save it here"
        } else {
            let r = words[indexPath.row]
            cell.textLabel?.text = "\(r.track.flagEmoji) \(r.word)" + (r.phonetic.isEmpty ? "" : " [\(r.phonetic)]")
            cell.detailTextLabel?.text = "\(r.category) · \(r.mean)"
        }
        return cell
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete, !words.isEmpty else { return }
        let r = words[indexPath.row]
        Storage.shared.deleteSavedWord(r.word, track: r.track, category: r.category)
        reloadWords()
    }
}

final class FlashcardNewVC: UIViewController {
    private let words: [SavedWordRecord]
    private var idx = 0
    private var flipped = false

    private let cardButton = UIButton(type: .system)
    private let countLabel = UILabel()

    init(words: [SavedWordRecord]) {
        self.words = words
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Flashcards"
        view.backgroundColor = MyThemes.shared.backgroundColor

        countLabel.font = .systemFont(ofSize: 13, weight: .bold)
        countLabel.textAlignment = .center
        countLabel.textColor = MyThemes.shared.subtextColor
        countLabel.translatesAutoresizingMaskIntoConstraints = false

        cardButton.backgroundColor = MyThemes.shared.cardBackgroundColor
        cardButton.layer.cornerRadius = 18
        cardButton.layer.borderWidth = 1
        cardButton.layer.borderColor = MyThemes.shared.borderColor.cgColor
        cardButton.titleLabel?.numberOfLines = 0
        cardButton.titleLabel?.textAlignment = .center
        cardButton.addTarget(self, action: #selector(flipCard), for: .touchUpInside)
        cardButton.translatesAutoresizingMaskIntoConstraints = false

        var prevCfg = UIButton.Configuration.bordered()
        prevCfg.title = "Previous"
        prevCfg.titleLineBreakMode = .byClipping
        prevCfg.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 6, bottom: 10, trailing: 6)
        prevCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 14, weight: .semibold)
            return out
        }
        var speakCfg = UIButton.Configuration.filled()
        speakCfg.title = "Speak"
        speakCfg.titleLineBreakMode = .byClipping
        speakCfg.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 6, bottom: 10, trailing: 6)
        speakCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 14, weight: .semibold)
            return out
        }
        var nextCfg = UIButton.Configuration.bordered()
        nextCfg.title = "Next"
        nextCfg.titleLineBreakMode = .byClipping
        nextCfg.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 6, bottom: 10, trailing: 6)
        nextCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 14, weight: .semibold)
            return out
        }

        let prevBtn = UIButton(configuration: prevCfg, primaryAction: UIAction { [weak self] _ in
            guard let self = self, !self.words.isEmpty else { return }
            self.idx = (self.idx - 1 + self.words.count) % self.words.count
            self.flipped = false
            self.renderCard()
        })
        let speakBtn = UIButton(configuration: speakCfg, primaryAction: UIAction { [weak self] _ in
            guard let self = self, self.idx < self.words.count else { return }
            let w = self.words[self.idx]
            AudioHelper.shared.speak(text: w.word, track: w.track)
        })
        let nextBtn = UIButton(configuration: nextCfg, primaryAction: UIAction { [weak self] _ in
            guard let self = self, !self.words.isEmpty else { return }
            self.idx = (self.idx + 1) % self.words.count
            self.flipped = false
            self.renderCard()
        })

        let controls = UIStackView(arrangedSubviews: [prevBtn, speakBtn, nextBtn])
        controls.axis = .horizontal
        controls.spacing = 12
        controls.distribution = .fillEqually
        controls.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(countLabel)
        view.addSubview(cardButton)
        view.addSubview(controls)

        NSLayoutConstraint.activate([
            countLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 18),
            countLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            cardButton.topAnchor.constraint(equalTo: countLabel.bottomAnchor, constant: 16),
            cardButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            cardButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -24),
            cardButton.heightAnchor.constraint(equalToConstant: 260),

            controls.topAnchor.constraint(equalTo: cardButton.bottomAnchor, constant: 20),
            controls.leadingAnchor.constraint(equalTo: cardButton.leadingAnchor),
            controls.trailingAnchor.constraint(equalTo: cardButton.trailingAnchor),
            controls.heightAnchor.constraint(equalToConstant: 46)
        ])
        renderCard()
    }

    @objc private func flipCard() {
        flipped.toggle()
        renderCard()
    }

    private func renderCard() {
        guard idx < words.count else { return }
        let r = words[idx]
        countLabel.text = "\(r.track.flagEmoji) \(r.track.displayName) · \(idx + 1) / \(words.count) (Tap card to flip)"
        let titleText = flipped
            ? "\(r.mean)\n\n[\(r.phonetic)]"
            : "\(r.word)\n\n\(r.level)"
        cardButton.setTitle(titleText, for: .normal)
        cardButton.setTitleColor(flipped ? r.track.tintColor : MyThemes.shared.textColor, for: .normal)
        cardButton.titleLabel?.font = .systemFont(ofSize: flipped ? 18 : 26, weight: .bold)
    }
}
