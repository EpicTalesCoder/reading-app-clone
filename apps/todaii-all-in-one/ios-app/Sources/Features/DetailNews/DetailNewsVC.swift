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

    private let translatePromptButton = UIButton(type: .system)
    private let lookupCard = UIView()
    private let lookupWordLabel = UILabel()
    private let lookupBadgeLabel = TagColorView()
    private let lookupMeanLabel = UILabel()
    private var pendingSelectedWord: String?
    private var lookupTask: Task<Void, Never>?
    private var currentLookupEntry: UnifiedDictEntry?
    private var activeLookupWord: String?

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
            self?.handleTextSelection(word)
        }
        bridge.onSelectionCleared = { [weak self] in
            self?.hideTranslatePrompt()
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

    private func makeCompactButtonConfig(
        title: String,
        imageName: String? = nil,
        filled: Bool = false,
        fontSize: CGFloat = 13,
        insets: NSDirectionalEdgeInsets = NSDirectionalEdgeInsets(top: 8, leading: 4, bottom: 8, trailing: 4)
    ) -> UIButton.Configuration {
        var cfg = filled ? UIButton.Configuration.filled() : UIButton.Configuration.bordered()
        cfg.title = title
        if let imageName = imageName {
            cfg.image = UIImage(systemName: imageName, withConfiguration: UIImage.SymbolConfiguration(pointSize: fontSize, weight: .semibold))
            cfg.imagePadding = 5
        }
        if filled {
            cfg.baseBackgroundColor = track.tintColor
            cfg.baseForegroundColor = .white
        } else {
            cfg.baseForegroundColor = track.tintColor
        }
        cfg.cornerStyle = .medium
        cfg.contentInsets = insets
        cfg.titleLineBreakMode = .byClipping
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: fontSize, weight: .semibold)
            return out
        }
        return cfg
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
        playButton.titleLabel?.numberOfLines = 1
        playButton.titleLabel?.lineBreakMode = .byClipping
        playButton.setContentHuggingPriority(.required, for: .horizontal)
        playButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        playButton.addTarget(self, action: #selector(togglePlayAudio), for: .touchUpInside)

        speedButton.setTitle(String(format: "%.2gx", MyUserDefault.shared.audioRate), for: .normal)
        speedButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        speedButton.titleLabel?.numberOfLines = 1
        speedButton.titleLabel?.lineBreakMode = .byClipping
        speedButton.setContentHuggingPriority(.required, for: .horizontal)
        speedButton.setContentCompressionResistancePriority(.required, for: .horizontal)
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
        toolbarStack.spacing = 6
        toolbarStack.translatesAutoresizingMaskIntoConstraints = false

        let actionSpecs: [(String, Selector)] = [
            ("Translate", #selector(openTranslate)),
            ("Repeat", #selector(openListenRepeat)),
            ("Analyze", #selector(openAnalysis)),
            ("Vocab", #selector(openVocabReview))
        ]
        for (titleText, sel) in actionSpecs {
            let btn = UIButton(configuration: makeCompactButtonConfig(title: titleText, fontSize: 13))
            btn.addTarget(self, action: sel, for: .touchUpInside)
            toolbarStack.addArrangedSubview(btn)
        }

        view.addSubview(audioBar)
        view.addSubview(webView)
        view.addSubview(toolbarStack)
        setupTranslatePromptButton()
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

            translatePromptButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -14),
            translatePromptButton.bottomAnchor.constraint(equalTo: toolbarStack.topAnchor, constant: -10),
            translatePromptButton.heightAnchor.constraint(equalToConstant: 38),

            lookupCard.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            lookupCard.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            lookupCard.bottomAnchor.constraint(equalTo: toolbarStack.topAnchor, constant: -8)
        ])
    }

    private func setupTranslatePromptButton() {
        var cfg = makeCompactButtonConfig(
            title: "Translate",
            imageName: "globe",
            filled: true,
            fontSize: 13,
            insets: NSDirectionalEdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14)
        )
        cfg.cornerStyle = .capsule
        translatePromptButton.configuration = cfg
        translatePromptButton.isHidden = true
        translatePromptButton.layer.shadowColor = UIColor.black.cgColor
        translatePromptButton.layer.shadowOpacity = 0.22
        translatePromptButton.layer.shadowOffset = CGSize(width: 0, height: 3)
        translatePromptButton.layer.shadowRadius = 6
        translatePromptButton.translatesAutoresizingMaskIntoConstraints = false
        translatePromptButton.addTarget(self, action: #selector(translatePromptTapped), for: .touchUpInside)
        view.addSubview(translatePromptButton)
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
        lookupWordLabel.lineBreakMode = .byTruncatingTail
        lookupWordLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        lookupBadgeLabel.isHidden = true

        let closeBtn = UIButton(type: .system, primaryAction: UIAction { [weak self] _ in
            self?.dismissLookupCard()
        })
        closeBtn.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeBtn.tintColor = MyThemes.shared.subtextColor
        closeBtn.setContentHuggingPriority(.required, for: .horizontal)
        closeBtn.setContentCompressionResistancePriority(.required, for: .horizontal)

        let headerRow = UIStackView(arrangedSubviews: [lookupWordLabel, lookupBadgeLabel, UIView(), closeBtn])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 8

        lookupMeanLabel.font = .systemFont(ofSize: 14, weight: .regular)
        lookupMeanLabel.textColor = MyThemes.shared.subtextColor
        lookupMeanLabel.numberOfLines = 4
        lookupMeanLabel.lineBreakMode = .byTruncatingTail

        let speakBtn = UIButton(configuration: makeCompactButtonConfig(title: "Pronounce", imageName: "speaker.wave.2.fill", filled: false, fontSize: 13), primaryAction: UIAction { [weak self] _ in
            guard let self = self, let word = self.currentLookupEntry?.word ?? self.activeLookupWord else { return }
            AudioHelper.shared.speak(text: word, track: self.track)
        })

        let saveBtn = UIButton(configuration: makeCompactButtonConfig(title: "Save", imageName: "bookmark.fill", filled: true, fontSize: 13), primaryAction: UIAction { [weak self] _ in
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

    private func hideTranslatePrompt() {
        pendingSelectedWord = nil
        translatePromptButton.isHidden = true
    }

    private func dismissLookupCard() {
        lookupTask?.cancel()
        lookupCard.isHidden = true
        currentLookupEntry = nil
        activeLookupWord = nil
    }

    @objc private func translatePromptTapped() {
        guard let word = pendingSelectedWord, !word.isEmpty else { return }
        hideTranslatePrompt()
        performLookupAndTranslate(for: word)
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

    private func handleTextSelection(_ rawWord: String) {
        let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'“”‘’「」『』()[]{}.,!?;:。、！？"))
        let cleaned = rawWord.trimmingCharacters(in: trimSet)
        guard !cleaned.isEmpty, cleaned.count <= 200 else {
            hideTranslatePrompt()
            return
        }
        pendingSelectedWord = cleaned
        translatePromptButton.isHidden = false
    }

    private func performLookupAndTranslate(for cleaned: String) {
        lookupTask?.cancel()
        activeLookupWord = cleaned
        currentLookupEntry = UnifiedDictEntry(word: cleaned, phonetic: "", mean: "Translating...", track: track)
        lookupWordLabel.text = cleaned
        lookupBadgeLabel.isHidden = true
        lookupMeanLabel.text = "Translating..."
        lookupCard.isHidden = false

        lookupTask = Task { [weak self] in
            guard let self = self else { return }
            let tl = TodaiiUnifiedAPIClient.effectiveTargetLanguage(for: self.track)
            async let dictHits = TodaiiUnifiedAPIClient.shared.searchDictionary(query: cleaned, track: self.track)
            async let googleRes: String? = try? TodaiiUnifiedAPIClient.shared.googleTranslate(text: cleaned, track: self.track, targetLang: tl)

            let hits = await dictHits
            let translated = await googleRes
            guard !Task.isCancelled else { return }

            let firstHit = hits.first
            let cleanTranslated = translated?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let mergedMean: String
            if !cleanTranslated.isEmpty, let dictMean = firstHit?.mean, !dictMean.isEmpty, !dictMean.localizedCaseInsensitiveContains(cleanTranslated) {
                mergedMean = "\(cleanTranslated)\n\(dictMean)"
            } else if !cleanTranslated.isEmpty {
                mergedMean = cleanTranslated
            } else if let dictMean = firstHit?.mean, !dictMean.isEmpty {
                mergedMean = dictMean
            } else {
                mergedMean = "Tap Save to keep '\(cleaned)' in your notebook."
            }

            let entry = UnifiedDictEntry(
                word: firstHit?.word ?? cleaned,
                phonetic: firstHit?.phonetic ?? "",
                mean: mergedMean,
                extraNote: firstHit?.extraNote ?? "Google Translate (\(tl))",
                levelBadge: firstHit?.levelBadge,
                examples: firstHit?.examples ?? [],
                track: self.track
            )

            await MainActor.run {
                guard !Task.isCancelled, self.activeLookupWord == cleaned else { return }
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
