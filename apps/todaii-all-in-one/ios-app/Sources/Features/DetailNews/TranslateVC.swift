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

        statusLabel.font = .systemFont(ofSize: 13, weight: .medium)
        statusLabel.textColor = MyThemes.shared.subtextColor
        statusLabel.numberOfLines = 0
        statusLabel.text = "Translating sentences via Google Translate..."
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

    private func renderHTMLOnly() {
        let isDark = MyThemes.shared.isDark(for: traitCollection)
        let trContent = translatedText.map {
            $0.replacingOccurrences(of: "\n", with: "<br>")
        } ?? "Translating..."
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
        renderHTMLOnly()

        Task {
            let translated = (try? await TodaiiUnifiedAPIClient.shared.googleTranslate(text: String(plain.prefix(1500)), track: track)) ?? "Translation unavailable offline."
            await MainActor.run {
                self.translatedText = translated
                self.statusLabel.text = "Bilingual view (\(track.googleTranslateSourceCode) -> \(MyUserDefault.shared.userLanguage))"
                let escaped = translated.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'").replacingOccurrences(of: "\n", with: "<br>")
                self.webView.evaluateJavaScript("if(document.getElementById('tr')){document.getElementById('tr').innerHTML='\(escaped)';}", completionHandler: nil)
            }
        }
    }
}
