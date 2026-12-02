import UIKit

// Port of WordsReviewVC (vocabulary tokens extracted from current article + quick Save to Notebook)
final class WordsReviewVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var entries: [UnifiedDictEntry] = []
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
        title = "Article Vocabulary"
        view.backgroundColor = MyThemes.shared.backgroundColor
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        view.addSubview(tableView)
        tableView.pinEdges(to: view.safeAreaLayoutGuide)
        extractKeywords()
    }

    private func extractKeywords() {
        let plain = (detail.title + " " + detail.textbody)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let tagger = NSLinguisticTagger(tagSchemes: [.tokenType], options: 0)
        tagger.string = plain
        var tokens: [String] = []
        var seen = Set<String>()
        tagger.enumerateTags(in: NSRange(location: 0, length: plain.utf16.count), unit: .word, scheme: .tokenType, options: [.omitPunctuation, .omitWhitespace]) { _, range, _ in
            let w = (plain as NSString).substring(with: range)
            if w.count >= 2 && seen.insert(w).inserted {
                tokens.append(w)
            }
        }
        var found: [UnifiedDictEntry] = []
        for tok in tokens.prefix(28) {
            if let first = OfflineLookupCoordinator.shared.searchOffline(query: tok, track: track).first {
                found.append(first)
            }
        }
        if found.isEmpty {
            found = OfflineLookupCoordinator.shared.searchOffline(query: track == .english ? "resilient" : (tokens.first ?? "日"), track: track)
        }
        entries = found
        tableView.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { entries.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "RevCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "RevCell")
        let e = entries[indexPath.row]
        cell.textLabel?.text = e.phonetic.isEmpty ? e.word : "\(e.word)  [\(e.phonetic)]"
        cell.detailTextLabel?.text = e.mean
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.accessoryType = .detailButton
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let e = entries[indexPath.row]
        Storage.shared.saveWord(e)
        AudioHelper.shared.speak(text: e.word, track: track)
        NotificationBanner.show(title: "Saved '\(e.word)' to \(track.displayName) Notebook", in: self)
    }
}
