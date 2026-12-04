import Foundation

// Port of EasyKoreanNews offline TOPIK & Romaja dictionary
// Evidence: OfflineData/korean/{kovi.txt, topik.txt}
final class OfflineKoreanLookup {
    static let shared = OfflineKoreanLookup()

    private let lock = NSLock()
    private var topikMap: [String: Int]?
    private var entries: [(word: String, romaja: String)]?

    private init() {}

    private func loadURL(filename: String) -> URL? {
        if let url = Bundle.main.url(forResource: filename, withExtension: nil, subdirectory: "OfflineData/korean") {
            return url
        }
        return Bundle.main.url(forResource: filename, withExtension: nil)
    }

    // Must be called with `lock` held.
    private func ensureTopikLoaded() -> [String: Int] {
        if let map = topikMap { return map }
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
        return map
    }

    // Must be called with `lock` held.
    private func ensureEntriesLoaded() -> [(word: String, romaja: String)] {
        if let entries = entries { return entries }
        var list: [(String, String)] = []
        if let url = loadURL(filename: "kovi.txt"),
           let raw = try? String(contentsOf: url, encoding: .utf8) {
            autoreleasepool {
                let trimmed = raw.trimmingCharacters(in: CharacterSet(charactersIn: "\" \n\r\t"))
                if !trimmed.isEmpty {
                    let tokens = trimmed.components(separatedBy: "\"\"")
                    list.reserveCapacity(tokens.count)
                    for token in tokens {
                        let cleanToken = token.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
                        let parts = cleanToken.split(separator: "#", maxSplits: 1)
                        if let w = parts.first {
                            let romaja = parts.count > 1 ? String(parts[1]) : ""
                            list.append((String(w), romaja))
                        }
                    }
                }
            }
        }
        entries = list
        return list
    }

    func topikLevel(for word: String) -> Int? {
        lock.lock()
        let map = ensureTopikLoaded()
        lock.unlock()
        return map[word]
    }

    var topikWordCount: Int {
        lock.lock()
        let count = ensureTopikLoaded().count
        lock.unlock()
        return count
    }

    func search(query: String, limit: Int = 25) -> [UnifiedDictEntry] {
        let trimmed = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
        let q = trimmed.lowercased()
        guard !q.isEmpty else { return [] }

        lock.lock()
        let topik = ensureTopikLoaded()
        let loadedEntries = ensureEntriesLoaded()
        lock.unlock()

        var hits: [UnifiedDictEntry] = []
        var seen = Set<String>()

        if let lvl = topik[trimmed] {
            seen.insert(trimmed)
            hits.append(UnifiedDictEntry(
                word: trimmed,
                phonetic: trimmed,
                mean: "TOPIK \(lvl == 1 ? "I" : "II") essential word",
                extraNote: "Offline TOPIK vocabulary",
                levelBadge: "TOPIK \(lvl == 1 ? "I" : "II")",
                track: .korean
            ))
        }

        for item in loadedEntries where hits.count < limit {
            if item.word == trimmed || item.word.contains(q) || item.romaja.lowercased().hasPrefix(q) {
                if seen.insert(item.word).inserted {
                    let lvl = topik[item.word]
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
        return hits
    }
}
