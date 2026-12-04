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
    }

    deinit {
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
            webView.bottomAnchor.constraint(equalTo: toolbarStack.topAnchor, constant: -8)
        ])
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

    private func lookupSelectedWord(_ word: String) {
        AudioHelper.shared.speak(text: word, track: track)
        Task {
            let hits = await TodaiiUnifiedAPIClient.shared.searchDictionary(query: word, track: track)
            let entry = hits.first ?? UnifiedDictEntry(word: word, phonetic: "", mean: "Tap Save to keep '\(word)' in your notebook.", track: track)
            await MainActor.run {
                let alert = UIAlertController(
                    title: entry.phonetic.isEmpty ? entry.word : "\(entry.word) [\(entry.phonetic)]",
                    message: entry.mean,
                    preferredStyle: .actionSheet
                )
                alert.addAction(UIAlertAction(title: "Save to Notebook", style: .default) { _ in
                    Storage.shared.saveWord(entry)
                    NotificationBanner.show(title: "Saved '\(entry.word)'", in: self)
                })
                alert.addAction(UIAlertAction(title: "Pronounce", style: .default) { _ in
                    AudioHelper.shared.speak(text: entry.word, track: self.track)
                })
                alert.addAction(UIAlertAction(title: "Close", style: .cancel))
                self.present(alert, animated: true)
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
