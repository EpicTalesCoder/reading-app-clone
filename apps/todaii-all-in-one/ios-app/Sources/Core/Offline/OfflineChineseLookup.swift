import Foundation

// Port of EasyChineseNews offline word, HSK tag & Hanzi dictionary
// Evidence: OfflineData/chinese/{hsk.txt, miniKanji.json, cnvi.txt}
final class OfflineChineseLookup {
    static let shared = OfflineChineseLookup()

    private var hskLevels: [String: Int]?
    private var hanVietMap: [String: String]?
    private var entries: [(word: String, pinyin: String, ascii: String)]?

    private init() {}

    private func loadURL(filename: String) -> URL? {
        if let url = Bundle.main.url(forResource: filename, withExtension: nil, subdirectory: "OfflineData/chinese") {
            return url
        }
        return Bundle.main.url(forResource: filename, withExtension: nil)
    }

    private func ensureHSKLoaded() {
        guard hskLevels == nil else { return }
        var map: [String: Int] = [:]
        if let url = loadURL(filename: "hsk.txt"),
           let raw = try? String(contentsOf: url, encoding: .utf8) {
            // Format: "爱:1八:1爸爸:1..." or newline separated
            let pattern = #"([^:\s\d]+):(\d)"#
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let ns = raw as NSString
                for m in regex.matches(in: raw, range: NSRange(location: 0, length: ns.length)) {
                    let w = ns.substring(with: m.range(at: 1))
                    let lvl = Int(ns.substring(with: m.range(at: 2))) ?? 1
                    map[w] = lvl
                }
            }
        }
        hskLevels = map
    }

    private func ensureHanVietLoaded() {
        guard hanVietMap == nil else { return }
        if let url = loadURL(filename: "miniKanji.json"),
           let data = try? Data(contentsOf: url),
           let dict = try? JSONDecoder().decode([String: String].self, from: data) {
            hanVietMap = dict
        } else {
            hanVietMap = [:]
        }
    }

    private func ensureEntriesLoaded() {
        guard entries == nil else { return }
        var list: [(String, String, String)] = []
        if let url = loadURL(filename: "cnvi.txt"),
           let raw = try? String(contentsOf: url, encoding: .utf8) {
            var cur = ""
            var inQ = false
            for ch in raw {
                if ch == "\"" {
                    if inQ {
                        let parts = cur.split(separator: " ", omittingEmptySubsequences: true)
                        if let w = parts.first {
                            let py = parts.count > 1 ? String(parts[1]) : ""
                            let ascii = parts.count > 2 ? String(parts[2]) : py
                            list.append((String(w), py, ascii.lowercased()))
                        }
                        cur = ""
                        inQ = false
                    } else {
                        inQ = true
                    }
                } else if inQ {
                    cur.append(ch)
                }
            }
        }
        entries = list
    }

    func hskLevel(for word: String) -> Int? {
        ensureHSKLoaded()
        return hskLevels?[word]
    }

    var hskWordCount: Int {
        ensureHSKLoaded()
        return hskLevels?.count ?? 0
    }

    func hanViet(for character: String) -> String? {
        ensureHanVietLoaded()
        return hanVietMap?[character]
    }

    func search(query: String, limit: Int = 25) -> [UnifiedDictEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        ensureHSKLoaded()
        ensureHanVietLoaded()
        ensureEntriesLoaded()

        var hits: [UnifiedDictEntry] = []
        var seen = Set<String>()

        if let hv = hanVietMap?[query] {
            seen.insert(query)
            let lvl = hskLevels?[query]
            hits.append(UnifiedDictEntry(
                word: query,
                phonetic: hv,
                mean: "Sino-Vietnamese / Hanzi reading: \(hv)",
                extraNote: lvl.map { "HSK \($0)" } ?? "Offline miniKanji index",
                levelBadge: lvl.map { "HSK\($0)" },
                track: .chinese
            ))
        }

        if let entries = entries {
            for item in entries where hits.count < limit {
                if item.word == query || item.ascii.hasPrefix(q) || item.pinyin.lowercased().contains(q) {
                    if seen.insert("\(item.word)-\(item.pinyin)").inserted {
                        let lvl = hskLevels?[item.word]
                        let hv = item.word.map { hanVietMap?[String($0)] ?? "" }.filter { !$0.isEmpty }.joined(separator: " ")
                        hits.append(UnifiedDictEntry(
                            word: item.word,
                            phonetic: item.pinyin,
                            mean: hv.isEmpty ? "Mandarin lexicon entry" : "Hán-Việt: \(hv)",
                            extraNote: lvl.map { "HSK \($0)" } ?? "Offline cnvi lexicon",
                            levelBadge: lvl.map { "HSK\($0)" },
                            track: .chinese
                        ))
                    }
                }
            }
        }
        return hits
    }
}
