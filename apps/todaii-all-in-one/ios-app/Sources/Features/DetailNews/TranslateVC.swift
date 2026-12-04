import UIKit
import WebKit

// Port of TranslateVC & translate.html bridge across all 4 Todaii apps
final class TranslateVC: UIViewController {
    private let webView = WKWebView()
    private let bridge = NativeWebViewBridge()
    private let statusLabel = UILabel()
    private let detail: ResultDetail
    private let track: TodaiiTrack
    private var translatedText: String?
    private var langItem: UIBarButtonItem?

    init(detail: ResultDetail, track: TodaiiTrack) {
        self.detail = detail
        self.track = track
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Bilingual Translation"
        view.backgroundColor = MyThemes.shared.backgroundColor
        bridge.attach(to: webView)

        setupNavItems()

        statusLabel.font = .systemFont(ofSize: 13, weight: .medium)
        statusLabel.textColor = MyThemes.shared.subtextColor
        statusLabel.numberOfLines = 1
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.adjustsFontSizeToFitWidth = true
        statusLabel.minimumScaleFactor = 0.85
        statusLabel.text = "Translating via Google Translate..."
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        webView.isOpaque = false
        webView.backgroundColor = MyThemes.shared.backgroundColor
        webView.scrollView.backgroundColor = MyThemes.shared.backgroundColor
        webView.translatesAutoresizingMaskIntoConstraints = false
        NotificationCenter.default.addObserver(self, selector: #selector(handleThemeChanged), name: .todaiiThemeDidChange, object: nil)

        view.addSubview(statusLabel)
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            statusLabel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),

            webView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 6),
            webView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        renderAndTranslate()
    }

    deinit {
        bridge.detach()
        NotificationCenter.default.removeObserver(self)
    }

    private func setupNavItems() {
        let retryItem = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(retryTranslate))
        let targetLang = TodaiiUnifiedAPIClient.effectiveTargetLanguage(for: track)
        let menu = buildLanguageMenu()
        let langBtn = UIBarButtonItem(title: targetLang.uppercased(), image: nil, primaryAction: nil, menu: menu)
        langItem = langBtn
        navigationItem.rightBarButtonItems = [retryItem, langBtn]
    }

    private func buildLanguageMenu() -> UIMenu {
        let options: [(String, String)] = [
            ("vi", "Tiếng Việt (VI)"),
            ("en", "English (EN)"),
            ("ja", "日本語 (JA)"),
            ("zh-CN", "中文 (ZH)"),
            ("ko", "한국어 (KO)")
        ]
        let current = TodaiiUnifiedAPIClient.effectiveTargetLanguage(for: track)
        let actions = options.map { code, title in
            UIAction(title: title, state: current == code ? .on : .off) { [weak self] _ in
                MyUserDefault.shared.userLanguage = code
                self?.langItem?.title = code.uppercased()
                self?.langItem?.menu = self?.buildLanguageMenu()
                self?.renderAndTranslate()
            }
        }
        return UIMenu(title: "Target Language", children: actions)
    }

    @objc private func retryTranslate() {
        renderAndTranslate()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            handleThemeChanged()
        }
    }

    @objc private func handleThemeChanged() {
        view.backgroundColor = MyThemes.shared.backgroundColor
        statusLabel.textColor = MyThemes.shared.subtextColor
        webView.backgroundColor = MyThemes.shared.backgroundColor
        webView.scrollView.backgroundColor = MyThemes.shared.backgroundColor
        renderHTMLOnly()
    }

    private func formattedTranslatedHTML(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { "<p>\($0)</p>" }
            .joined()
    }

    private func renderHTMLOnly() {
        let isDark = MyThemes.shared.isDark(for: traitCollection)
        let trContent = translatedText.map { formattedTranslatedHTML($0) } ?? "<p>Translating...</p>"
        let html = bridge.renderHTML(
            templateName: "translate",
            track: track,
            bodyHTML: "<div id='orig'>\(detail.textbody)</div><hr><div id='tr'>\(trContent)</div>",
            isDark: isDark
        )
        webView.loadHTMLString(html, baseURL: Bundle.main.bundleURL)
    }

    private func renderAndTranslate() {
        let plain = detail.textbody.todaiiPlainText
        let tl = TodaiiUnifiedAPIClient.effectiveTargetLanguage(for: track)
        translatedText = nil
        statusLabel.text = "Translating (\(track.googleTranslateSourceCode) → \(tl))..."
        renderHTMLOnly()

        Task {
            do {
                let translated = try await TodaiiUnifiedAPIClient.shared.googleTranslate(
                    text: String(plain.prefix(4000)),
                    track: track,
                    targetLang: tl
                )
                await MainActor.run {
                    self.translatedText = translated
                    self.statusLabel.text = "Google Translate (\(self.track.googleTranslateSourceCode) → \(tl))"
                    self.renderHTMLOnly()
                }
            } catch {
                await MainActor.run {
                    self.translatedText = "Could not reach translation service. Tap refresh to try again."
                    self.statusLabel.text = "Translation unavailable — check network & tap refresh"
                    self.renderHTMLOnly()
                }
            }
        }
    }
}
