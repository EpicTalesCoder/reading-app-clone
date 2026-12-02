import UIKit
import WebKit

// Port of EasyJapaneseNews Features/analysisWord/AnalysisWordVC.swift + analysis_word.html
final class AnalysisWordVC: UIViewController {
    private let webView = WKWebView()
    private let bridge = NativeWebViewBridge()
    private let detail: ResultDetail
    private let track: TodaiiTrack

    init(detail: ResultDetail, track: TodaiiTrack) {
        self.detail = detail
        self.track = track
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Word & Level Analysis"
        view.backgroundColor = MyThemes.shared.backgroundColor
        bridge.attach(to: webView)
        view.addSubview(webView)
        webView.pinEdges(to: view.safeAreaLayoutGuide)
        renderBreakdown()
    }

    private func renderBreakdown() {
        let plain = (detail.title + " " + detail.textbody)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let body: String
        if track == .japanese {
            let counts = OfflineJapaneseLookup.shared.analyzeArticleJLPTDistribution(text: plain)
            let rows = ["N5", "N4", "N3", "N2", "N1"].map { lvl in
                "<li><b>\(lvl)</b>: \(counts[lvl] ?? 0) matched tokens</li>"
            }.joined()
            body = "<h3>JLPT Vocabulary Breakdown</h3><ul>\(rows)</ul><div>\(detail.textbody)</div>"
        } else {
            let tokenCount = plain.split(whereSeparator: { $0.isWhitespace || $0.isPunctuation }).count
            body = "<h3>\(track.displayName) Reading Analysis</h3><p>Total units/words scanned: <b>\(tokenCount)</b></p><div>\(detail.textbody)</div>"
        }
        let html = bridge.renderHTML(templateName: "analysis_word", track: track, bodyHTML: body)
        webView.loadHTMLString(html, baseURL: Bundle.main.bundleURL)
    }
}
