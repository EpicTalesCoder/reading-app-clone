import UIKit
import WebKit

// Port of EasyJapaneseNews.DetailNewsVC, EasyChineseNews.DetailNewsVC (0x101180d98),
// EasyKoreanNews.DetailNewsVC (0x101169110), EasyEnglishNews.DetailNewsVC (0x10242a89c)
final class DetailNewsVC: UIViewController {
    private let webView = WKWebView()
    private let bridge = NativeWebViewBridge()
    private let audioBar = UIView()
    private let playButton = UIButton(type: .system)
    private let speedButton = UIButton(type: .system)
    private let toolbarStack = UIStackView()

    private let news: News
    private let track: TodaiiTrack
    private var detail: ResultDetail
    private var favItem: UIBarButtonItem?

    private let lookupCard = UIView()
    private let lookupWordLabel = UILabel()
    private let lookupBadgeLabel = TagColorView()
    private let lookupMeanLabel = UILabel()
    private var lookupDebounceWorkItem: DispatchWorkItem?
    private var lookupTask: Task<Void, Never>?
    private var currentLookupEntry: UnifiedDictEntry?
    private var lastLookedUpWord: String?

    init(news: News, track: TodaiiTrack) {
        self.news = news
        self.track = track
        if let body = news.bodyHTML, !body.isEmpty {
            let breakdown = track == .japanese ? OfflineJapaneseLookup.shared.analyzeArticleJLPTDistribution(text: news.title + " " + news.desc) : [:]
            self.detail = ResultDetail(
                id: news.id,
                title: news.rawTitleHTML ?? news.title,
                desc: news.desc,
                textbody: body,
                textmore: news.textmoreHTML ?? "",
                audio: news.audio,
                video: news.video,
                image: news.image,
                sourceName: news.sourceName,
                pubDate: news.pubDate,
                link: news.link,
                level: news.level,
                levelBreakdown: breakdown
            )
        } else {
            self.detail = OfflineLookupCoordinator.shared.fallbackNewsDetail(from: news, track: track)
        }
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MyThemes.shared.backgroundColor
        title = news.sourceName ?? track.displayName
        setupNavItems()
        setupLayout()
        bridge.attach(to: webView)
        bridge.onLookupText = { [weak self] word in
            self?.lookupSelectedWord(word)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(renderArticle), name: .todaiiSettingsDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(renderArticle), name: .todaiiThemeDidChange, object: nil)

        Storage.shared.markNewsRead(news: news, track: track)
        AudioHelper.shared.onPlaybackStateChanged = { [weak self] playing in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.playButton.setImage(UIImage(systemName: playing ? "stop.fill" : "play.fill"), for: .normal)
                self.playButton.setTitle(playing ? " Stop" : " Listen", for: .normal)
            }
        }
        applyThemeColors()
        renderArticle()
        loadRemoteDetail()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyThemeColors()
            renderArticle()
        }
    }

    private func applyThemeColors() {
        let themes = MyThemes.shared
        view.backgroundColor = themes.backgroundColor
        webView.isOpaque = false
        webView.backgroundColor = themes.backgroundColor
        webView.scrollView.backgroundColor = themes.backgroundColor
        audioBar.backgroundColor = themes.cardBackgroundColor
        audioBar.layer.borderColor = themes.borderColor.resolvedColor(with: traitCollection).cgColor
        speedButton.tintColor = themes.textColor
        lookupCard.backgroundColor = themes.cardBackgroundColor
        lookupCard.layer.borderColor = themes.borderColor.resolvedColor(with: traitCollection).cgColor
        lookupWordLabel.textColor = themes.textColor
        lookupMeanLabel.textColor = themes.subtextColor
    }

    deinit {
        lookupDebounceWorkItem?.cancel()
        lookupTask?.cancel()
        bridge.detach()
        NotificationCenter.default.removeObserver(self)
        AudioHelper.shared.stop()
    }

    private func setupNavItems() {
        let isFav = Storage.shared.isNewsFavorite(id: news.id, track: track)
        let fav = UIBarButtonItem(
            image: UIImage(systemName: isFav ? "bookmark.fill" : "bookmark"),
            style: .plain,
            target: self,
            action: #selector(toggleFavorite)
        )
        favItem = fav
        let settings = UIBarButtonItem(
            image: UIImage(systemName: "textformat.size"),
            style: .plain,
            target: self,
            action: #selector(openSettings)
        )
        navigationItem.rightBarButtonItems = [settings, fav]
    }

    private func setupLayout() {
        webView.isOpaque = false
        webView.backgroundColor = MyThemes.shared.backgroundColor
        webView.translatesAutoresizingMaskIntoConstraints = false

        audioBar.backgroundColor = MyThemes.shared.cardBackgroundColor
        audioBar.layer.borderColor = MyThemes.shared.borderColor.cgColor
        audioBar.layer.borderWidth = 1
        audioBar.layer.cornerRadius = 14
        audioBar.translatesAutoresizingMaskIntoConstraints = false

        playButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
        playButton.setTitle(" Listen", for: .normal)
        playButton.tintColor = track.tintColor
        playButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        playButton.addTarget(self, action: #selector(togglePlayAudio), for: .touchUpInside)

        speedButton.setTitle(String(format: "%.2gx", MyUserDefault.shared.audioRate), for: .normal)
        speedButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        speedButton.tintColor = MyThemes.shared.textColor
        speedButton.addTarget(self, action: #selector(cycleSpeed), for: .touchUpInside)

        let audioStack = UIStackView(arrangedSubviews: [playButton, UIView(), speedButton])
        audioStack.axis = .horizontal
        audioStack.alignment = .center
        audioStack.translatesAutoresizingMaskIntoConstraints = false
        audioBar.addSubview(audioStack)
        audioStack.pinEdges(to: audioBar, insets: UIEdgeInsets(top: 6, left: 14, bottom: 6, right: 14))

        toolbarStack.axis = .horizontal
        toolbarStack.distribution = .fillEqually
        toolbarStack.spacing = 8
        toolbarStack.translatesAutoresizingMaskIntoConstraints = false

        let actionSpecs: [(String, Selector)] = [
            ("Translate", #selector(openTranslate)),
            ("Repeat", #selector(openListenRepeat)),
            ("Analyze", #selector(openAnalysis)),
            ("Vocab", #selector(openVocabReview))
        ]
        for (titleText, sel) in actionSpecs {
            var cfg = UIButton.Configuration.bordered()
            cfg.title = titleText
            cfg.baseForegroundColor = track.tintColor
            cfg.cornerStyle = .medium
            let btn = UIButton(configuration: cfg)
            btn.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            btn.addTarget(self, action: sel, for: .touchUpInside)
            toolbarStack.addArrangedSubview(btn)
        }

        view.addSubview(audioBar)
        view.addSubview(webView)
        view.addSubview(toolbarStack)
        setupLookupCard()

        NSLayoutConstraint.activate([
            audioBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            audioBar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            audioBar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            audioBar.heightAnchor.constraint(equalToConstant: 44),

            toolbarStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            toolbarStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            toolbarStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            toolbarStack.heightAnchor.constraint(equalToConstant: 40),

            webView.topAnchor.constraint(equalTo: audioBar.bottomAnchor, constant: 6),
            webView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: toolbarStack.topAnchor, constant: -8),

            lookupCard.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            lookupCard.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            lookupCard.bottomAnchor.constraint(equalTo: toolbarStack.topAnchor, constant: -8)
        ])
    }

    private func setupLookupCard() {
        lookupCard.isHidden = true
        lookupCard.backgroundColor = MyThemes.shared.cardBackgroundColor
        lookupCard.layer.cornerRadius = 16
        lookupCard.layer.borderWidth = 1
        lookupCard.layer.borderColor = MyThemes.shared.borderColor.cgColor
        lookupCard.layer.shadowColor = UIColor.black.cgColor
        lookupCard.layer.shadowOpacity = 0.16
        lookupCard.layer.shadowOffset = CGSize(width: 0, height: 4)
        lookupCard.layer.shadowRadius = 10
        lookupCard.translatesAutoresizingMaskIntoConstraints = false

        lookupWordLabel.font = .systemFont(ofSize: 16, weight: .bold)
        lookupWordLabel.textColor = MyThemes.shared.textColor
        lookupWordLabel.numberOfLines = 2
        lookupWordLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        lookupBadgeLabel.isHidden = true
        lookupBadgeLabel.setContentHuggingPriority(.required, for: .horizontal)

        let closeBtn = UIButton(type: .system, primaryAction: UIAction { [weak self] _ in
            self?.dismissLookupCard()
        })
        closeBtn.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeBtn.tintColor = MyThemes.shared.subtextColor
        closeBtn.setContentHuggingPriority(.required, for: .horizontal)

        let headerRow = UIStackView(arrangedSubviews: [lookupWordLabel, lookupBadgeLabel, UIView(), closeBtn])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 8

        lookupMeanLabel.font = .systemFont(ofSize: 14, weight: .regular)
        lookupMeanLabel.textColor = MyThemes.shared.subtextColor
        lookupMeanLabel.numberOfLines = 4

        var speakCfg = UIButton.Configuration.bordered()
        speakCfg.title = "Pronounce"
        speakCfg.image = UIImage(systemName: "speaker.wave.2.fill")
        speakCfg.imagePadding = 5
        speakCfg.baseForegroundColor = track.tintColor
        speakCfg.cornerStyle = .medium
        let speakBtn = UIButton(configuration: speakCfg, primaryAction: UIAction { [weak self] _ in
            guard let self = self, let word = self.currentLookupEntry?.word ?? self.lastLookedUpWord else { return }
            AudioHelper.shared.speak(text: word, track: self.track)
        })

        var saveCfg = UIButton.Configuration.filled()
        saveCfg.title = "Save"
        saveCfg.image = UIImage(systemName: "bookmark.fill")
        saveCfg.imagePadding = 5
        saveCfg.baseBackgroundColor = track.tintColor
        saveCfg.cornerStyle = .medium
        let saveBtn = UIButton(configuration: saveCfg, primaryAction: UIAction { [weak self] _ in
            guard let self = self, let entry = self.currentLookupEntry else { return }
            Storage.shared.saveWord(entry)
            NotificationBanner.show(title: "Saved '\(entry.word)'", in: self)
        })

        let actionsRow = UIStackView(arrangedSubviews: [speakBtn, saveBtn])
        actionsRow.axis = .horizontal
        actionsRow.distribution = .fillEqually
        actionsRow.spacing = 10

        let stack = UIStackView(arrangedSubviews: [headerRow, lookupMeanLabel, actionsRow])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        lookupCard.addSubview(stack)
        stack.pinEdges(to: lookupCard, insets: UIEdgeInsets(top: 12, left: 14, bottom: 12, right: 14))
        view.addSubview(lookupCard)
    }

    private func dismissLookupCard() {
        lookupDebounceWorkItem?.cancel()
        lookupTask?.cancel()
        lookupCard.isHidden = true
        currentLookupEntry = nil
        lastLookedUpWord = nil
    }

    @objc private func renderArticle() {
        applyThemeColors()
        let isDark = MyThemes.shared.isDark(for: traitCollection)
        let titleHTML = detail.title
        let meta = [detail.sourceName ?? track.displayName, detail.pubDate ?? ""]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        var imageHTML = ""
        if let img = detail.image, !img.isEmpty, !detail.textbody.contains(img) {
            imageHTML = "<p><img src='\(img)' alt=''></p>"
        }
        let headerHTML = "<h2 class='news-title' style='margin-top:0'>\(titleHTML)</h2><p class='news-date'>\(meta)</p>\(imageHTML)"
        let body = headerHTML + detail.textbody + (detail.textmore.isEmpty ? "" : "<hr>" + detail.textmore)
        let fullHTML = bridge.renderHTML(templateName: "news", track: track, bodyHTML: body, isDark: isDark)
        webView.loadHTMLString(fullHTML, baseURL: Bundle.main.bundleURL)
    }

    private func loadRemoteDetail() {
        guard !news.id.contains("_offline_") && !news.id.hasPrefix("myreading_") else { return }
        Task {
            if let remote = try? await TodaiiUnifiedAPIClient.shared.fetchNewsDetail(track: track, id: news.id, fallbackNews: news),
               !remote.textbody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                await MainActor.run {
                    self.detail = remote
                    self.renderArticle()
                }
            }
        }
    }

    private func lookupSelectedWord(_ rawWord: String) {
        let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'“”‘’「」『』()[]{}.,!?;:。、！？"))
        let cleaned = rawWord.trimmingCharacters(in: trimSet)
        guard !cleaned.isEmpty, cleaned.count <= 120 else { return }
        if cleaned == lastLookedUpWord && !lookupCard.isHidden {
            return
        }

        lookupDebounceWorkItem?.cancel()
        lookupTask?.cancel()

        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.lastLookedUpWord = cleaned
            self.currentLookupEntry = UnifiedDictEntry(word: cleaned, phonetic: "", mean: "Looking up...", track: self.track)
            self.lookupWordLabel.text = cleaned
            self.lookupBadgeLabel.isHidden = true
            self.lookupMeanLabel.text = "Looking up..."
            self.lookupCard.isHidden = false

            self.lookupTask = Task { [weak self] in
                guard let self = self else { return }
                let hits = await TodaiiUnifiedAPIClient.shared.searchDictionary(query: cleaned, track: self.track)
                guard !Task.isCancelled else { return }
                let entry = hits.first ?? UnifiedDictEntry(
                    word: cleaned,
                    phonetic: "",
                    mean: "Tap Save to keep '\(cleaned)' in your notebook.",
                    track: self.track
                )
                await MainActor.run {
                    guard !Task.isCancelled, self.lastLookedUpWord == cleaned else { return }
                    self.currentLookupEntry = entry
                    self.lookupWordLabel.text = entry.phonetic.isEmpty ? entry.word : "\(entry.word)  [\(entry.phonetic)]"
                    if let badge = entry.levelBadge, !badge.isEmpty {
                        self.lookupBadgeLabel.configure(text: badge, color: TagColorView.colorForLevelBadge(badge, track: self.track))
                        self.lookupBadgeLabel.isHidden = false
                    } else {
                        self.lookupBadgeLabel.isHidden = true
                    }
                    self.lookupMeanLabel.text = entry.mean.isEmpty ? entry.extraNote : entry.mean
                    self.lookupCard.isHidden = false
                }
            }
        }
        lookupDebounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: work)
    }

    @objc private func toggleFavorite() {
        let nowFav = Storage.shared.toggleNewsFavorite(news: news, track: track)
        favItem?.image = UIImage(systemName: nowFav ? "bookmark.fill" : "bookmark")
        NotificationBanner.show(title: nowFav ? "Saved to Favorites" : "Removed from Favorites", in: self)
    }

    @objc private func openSettings() {
        let vc = DetailSettingsView(track: track)
        vc.onSettingsUpdated = { [weak self] in self?.renderArticle() }
        let nav = UINavigationController(rootViewController: vc)
        present(nav, animated: true)
    }

    @objc private func togglePlayAudio() {
        if AudioHelper.shared.isPlaying {
            AudioHelper.shared.stop()
            playButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
            playButton.setTitle(" Listen", for: .normal)
        } else {
            let fallbackText = detail.title + ". " + detail.desc
            AudioHelper.shared.playAudioURL(detail.audio, fallbackText: fallbackText, track: track)
            playButton.setImage(UIImage(systemName: "stop.fill"), for: .normal)
            playButton.setTitle(" Stop", for: .normal)
        }
    }

    @objc private func cycleSpeed() {
        let rates: [Float] = [0.75, 1.0, 1.15, 1.35]
        let cur = MyUserDefault.shared.audioRate
        let next = rates.first(where: { $0 > cur + 0.02 }) ?? rates[0]
        AudioHelper.shared.setPlaybackRate(next)
        speedButton.setTitle(String(format: "%.2gx", next), for: .normal)
    }

    @objc private func openTranslate() {
        navigationController?.pushViewController(TranslateVC(detail: detail, track: track), animated: true)
    }

    @objc private func openListenRepeat() {
        navigationController?.pushViewController(ListenRepeatVC(detail: detail, track: track), animated: true)
    }

    @objc private func openAnalysis() {
        navigationController?.pushViewController(AnalysisWordVC(detail: detail, track: track), animated: true)
    }

    @objc private func openVocabReview() {
        navigationController?.pushViewController(WordsReviewVC(detail: detail, track: track), animated: true)
    }
}
