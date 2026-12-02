import Foundation

// Port of EasyKoreanNews offline TOPIK & Romaja dictionary
// Evidence: OfflineData/korean/{kovi.txt, topik.txt}
final class OfflineKoreanLookup {
    static let shared = OfflineKoreanLookup()

    private var topikMap: [String: Int]?
    private var entries: [(word: String, romaja: String)]?

    private init() {}

    private func loadURL(filename: String) -> URL? {
        if let url = Bundle.main.url(forResource: filename, withExtension: nil, subdirectory: "OfflineData/korean") {
            return url
        }
        return Bundle.main.url(forResource: filename, withExtension: nil)
    }

    private func ensureTopikLoaded() {
        guard topikMap == nil else { return }
        var map: [String: Int] = [:]
        if let url = loadURL(filename: "topik.txt"),
           let raw = try? String(contentsOf: url, encoding: .utf8) {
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
        topikMap = map
    }

    private func ensureEntriesLoaded() {
        guard entries == nil else { return }
        var list: [(String, String)] = []
        if let url = loadURL(filename: "kovi.txt"),
           let raw = try? String(contentsOf: url, encoding: .utf8) {
            var cur = ""
            var inQ = false
            for ch in raw {
                if ch == "\"" {
                    if inQ {
                        let parts = cur.split(separator: "#", maxSplits: 1)
                        if let w = parts.first {
                            let romaja = parts.count > 1 ? String(parts[1]) : ""
                            list.append((String(w), romaja))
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

    func topikLevel(for word: String) -> Int? {
        ensureTopikLoaded()
        return topikMap?[word]
    }

    var topikWordCount: Int {
        ensureTopikLoaded()
        return topikMap?.count ?? 0
    }

    func search(query: String, limit: Int = 25) -> [UnifiedDictEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        ensureTopikLoaded()
        ensureEntriesLoaded()

        var hits: [UnifiedDictEntry] = []
        var seen = Set<String>()

        if let lvl = topikMap?[query] {
            seen.insert(query)
            hits.append(UnifiedDictEntry(
                word: query,
                phonetic: query,
                mean: "TOPIK \(lvl == 1 ? "I" : "II") essential word",
                extraNote: "Offline TOPIK vocabulary",
                levelBadge: "TOPIK \(lvl == 1 ? "I" : "II")",
                track: .korean
            ))
        }

        if let entries = entries {
            for item in entries where hits.count < limit {
                if item.word == query || item.word.contains(q) || item.romaja.lowercased().hasPrefix(q) {
                    if seen.insert(item.word).inserted {
                        let lvl = topikMap?[item.word]
                        hits.append(UnifiedDictEntry(
                            word: item.word,
                            phonetic: item.romaja,
                            mean: "Korean lexicon entry (\(item.romaja))",
                            extraNote: lvl.map { "TOPIK \($0 == 1 ? "I" : "II")" } ?? "Offline kovi lexicon",
                            levelBadge: lvl.map { "TOPIK \($0 == 1 ? "I" : "II")" },
                            track: .korean
                        ))
                    }
                }
            }
        }
        return hits
    }
}
