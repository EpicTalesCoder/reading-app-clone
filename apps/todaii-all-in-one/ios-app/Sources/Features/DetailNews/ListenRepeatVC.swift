import UIKit
import WebKit

// Port of ListenRepeatVC & sentence.html bridge across all 4 Todaii apps
final class ListenRepeatVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let webView = WKWebView()
    private let bridge = NativeWebViewBridge()
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let sentences: [String]
    private let detail: ResultDetail
    private let track: TodaiiTrack
    private var selectedIndex = 0

    init(detail: ResultDetail, track: TodaiiTrack) {
        self.detail = detail
        self.track = track
        let plain = (detail.title + "\n" + detail.textbody)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let parts = plain.components(separatedBy: CharacterSet(charactersIn: "。\n.!?"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count > 3 }
        self.sentences = parts.isEmpty ? [detail.title] : parts
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Listen & Repeat"
        view.backgroundColor = MyThemes.shared.backgroundColor
        bridge.attach(to: webView)

        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.isOpaque = false
        webView.backgroundColor = MyThemes.shared.backgroundColor

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(webView)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            webView.heightAnchor.constraint(equalToConstant: 140),

            tableView.topAnchor.constraint(equalTo: webView.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])

        renderFocusedSentence()
    }

    private func renderFocusedSentence() {
        let s = sentences[min(selectedIndex, sentences.count - 1)]
        let html = bridge.renderHTML(templateName: "sentence", track: track, bodyHTML: "<p>\(s)</p>")
        webView.loadHTMLString(html, baseURL: Bundle.main.bundleURL)
        AudioHelper.shared.speak(text: s, track: track)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { sentences.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "SentCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "SentCell")
        cell.textLabel?.text = sentences[indexPath.row]
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.font = MyThemes.shared.uiFont(size: 15, track: track)
        cell.detailTextLabel?.text = "Tap to speak sentence #\(indexPath.row + 1)"
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.accessoryType = (indexPath.row == selectedIndex) ? .checkmark : .none
        cell.tintColor = track.tintColor
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        selectedIndex = indexPath.row
        tableView.reloadData()
        renderFocusedSentence()
    }
}
