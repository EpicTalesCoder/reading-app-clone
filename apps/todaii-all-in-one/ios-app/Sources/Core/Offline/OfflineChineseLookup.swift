import Foundation

// Port of EasyChineseNews offline word, HSK tag & Hanzi dictionary
// Evidence: OfflineData/chinese/{hsk.txt, miniKanji.json, cnvi.txt}
final class OfflineChineseLookup {
    static let shared = OfflineChineseLookup()

    private let lock = NSLock()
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

    // Must be called with `lock` held.
    private func ensureHSKLoaded() -> [String: Int] {
        if let map = hskLevels { return map }
        var map: [String: Int] = [:]
        if let url = loadURL(filename: "hsk.txt"),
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
        hskLevels = map
        return map
    }

    // Must be called with `lock` held.
    private func ensureHanVietLoaded() -> [String: String] {
        if let map = hanVietMap { return map }
        let loaded: [String: String]
        if let url = loadURL(filename: "miniKanji.json"),
           let data = try? Data(contentsOf: url),
           let dict = try? JSONDecoder().decode([String: String].self, from: data) {
            loaded = dict
        } else {
            loaded = [:]
        }
        hanVietMap = loaded
        return loaded
    }

    // Must be called with `lock` held.
    private func ensureEntriesLoaded() -> [(word: String, pinyin: String, ascii: String)] {
        if let entries = entries { return entries }
        var list: [(String, String, String)] = []
        if let url = loadURL(filename: "cnvi.txt"),
           let raw = try? String(contentsOf: url, encoding: .utf8) {
            autoreleasepool {
                let trimmed = raw.trimmingCharacters(in: CharacterSet(charactersIn: "\" \n\r\t"))
                if !trimmed.isEmpty {
                    let tokens = trimmed.components(separatedBy: "\"\"")
                    list.reserveCapacity(tokens.count)
                    for token in tokens {
                        let cleanToken = token.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
                        let parts = cleanToken.split(separator: " ", omittingEmptySubsequences: true)
                        if let w = parts.first {
                            let py = parts.count > 1 ? String(parts[1]) : ""
                            let ascii = parts.count > 2 ? String(parts[2]) : py
                            list.append((String(w), py, ascii.lowercased()))
                        }
                    }
                }
            }
        }
        entries = list
        return list
    }

    func hskLevel(for word: String) -> Int? {
        lock.lock()
        let map = ensureHSKLoaded()
        lock.unlock()
        return map[word]
    }

    var hskWordCount: Int {
        lock.lock()
        let count = ensureHSKLoaded().count
        lock.unlock()
        return count
    }

    func hanViet(for character: String) -> String? {
        lock.lock()
        let map = ensureHanVietLoaded()
        lock.unlock()
        return map[character]
    }

    func search(query: String, limit: Int = 25) -> [UnifiedDictEntry] {
        let trimmed = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
        let q = trimmed.lowercased()
        guard !q.isEmpty else { return [] }

        lock.lock()
        let hsk = ensureHSKLoaded()
        let hvMap = ensureHanVietLoaded()
        let loadedEntries = ensureEntriesLoaded()
        lock.unlock()

        var hits: [UnifiedDictEntry] = []
        var seen = Set<String>()

        if let hv = hvMap[trimmed] {
            seen.insert(trimmed)
            let lvl = hsk[trimmed]
            hits.append(UnifiedDictEntry(
                word: trimmed,
                phonetic: hv,
                mean: "Sino-Vietnamese / Hanzi reading: \(hv)",
                extraNote: lvl.map { "HSK \($0)" } ?? "Offline miniKanji index",
                levelBadge: lvl.map { "HSK\($0)" },
                track: .chinese
            ))
        }

        for item in loadedEntries where hits.count < limit {
            if item.word == trimmed || item.ascii.hasPrefix(q) || item.pinyin.lowercased().contains(q) {
                if seen.insert("\(item.word)-\(item.pinyin)").inserted {
                    let lvl = hsk[item.word]
                    let hv = item.word.map { hvMap[String($0)] ?? "" }.filter { !$0.isEmpty }.joined(separator: " ")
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
        return hits
    }
}
