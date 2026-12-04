import Foundation

// Port of EasyJapaneseNews offline dictionary & JLPT word analyzer
// Evidence: OfflineData/japanese/{lv_word.json, conjugation.txt, jaen.txt}
final class OfflineJapaneseLookup {
    static let shared = OfflineJapaneseLookup()

    private struct RawJLPTWord: Decodable {
        let level: Int
        let phonetic: String
        let word: String
    }

    private let lock = NSLock()
    private var jlptMap: [String: (level: Int, phonetic: String)]?
    private var conjugationEntries: [(word: String, reading: String, pos: String)]?
    private var dictEntries: [(word: String, reading: String, normalized: String)]?

    private init() {}

    private func loadURL(filename: String) -> URL? {
        if let url = Bundle.main.url(forResource: filename, withExtension: nil, subdirectory: "OfflineData/japanese") {
            return url
        }
        return Bundle.main.url(forResource: filename, withExtension: nil)
    }

    // Must be called with `lock` held.
    private func ensureJLPTLoaded() -> [String: (level: Int, phonetic: String)] {
        if let map = jlptMap { return map }
        var map: [String: (Int, String)] = [:]
        if let url = loadURL(filename: "lv_word.json"),
           let data = try? Data(contentsOf: url),
           let items = try? JSONDecoder().decode([RawJLPTWord].self, from: data) {
            map.reserveCapacity(items.count)
            for item in items where !item.word.isEmpty {
                map[item.word] = (item.level, item.phonetic)
            }
        }
        jlptMap = map
        return map
    }

    // Must be called with `lock` held.
    private func ensureConjugationsLoaded() -> [(word: String, reading: String, pos: String)] {
        if let entries = conjugationEntries { return entries }
        var list: [(String, String, String)] = []
        if let url = loadURL(filename: "conjugation.txt"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            autoreleasepool {
                let tokens = parseQuotedTokens(text)
                list.reserveCapacity(tokens.count)
                for token in tokens {
                    let parts = token.split(separator: " ", omittingEmptySubsequences: true)
                    if parts.count >= 3 {
                        list.append((String(parts[0]), String(parts[1]), String(parts[2])))
                    } else if parts.count == 2 {
                        list.append((String(parts[0]), "", String(parts[1])))
                    }
                }
            }
        }
        conjugationEntries = list
        return list
    }

    // Must be called with `lock` held.
    private func ensureDictLoaded() -> [(word: String, reading: String, normalized: String)] {
        if let entries = dictEntries { return entries }
        var list: [(String, String, String)] = []
        if let url = loadURL(filename: "jaen.txt"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            autoreleasepool {
                let tokens = parseQuotedTokens(text)
                list.reserveCapacity(tokens.count)
                for token in tokens {
                    let parts = token.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
                    if let head = parts.first {
                        let word = String(head)
                        let reading = parts.count > 1 ? String(parts[1]) : ""
                        list.append((word, reading, token.lowercased()))
                    }
                }
            }
        }
        dictEntries = list
        return list
    }

    private func parseQuotedTokens(_ raw: String) -> [String] {
        let quoteChars = CharacterSet(charactersIn: "\" \n\r\t")
        let trimmed = raw.trimmingCharacters(in: quoteChars)
        guard !trimmed.isEmpty else { return [] }
        return trimmed
            .components(separatedBy: "\"\"")
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }
            .filter { !$0.isEmpty }
    }

    func jlptLevel(for word: String) -> Int? {
        lock.lock()
        let map = ensureJLPTLoaded()
        lock.unlock()
        return map[word]?.level
    }

    var jlptWordCount: Int {
        lock.lock()
        let count = ensureJLPTLoaded().count
        lock.unlock()
        return count
    }

    func search(query: String, limit: Int = 25) -> [UnifiedDictEntry] {
        let trimmed = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
        let q = trimmed.lowercased()
        guard !q.isEmpty else { return [] }

        lock.lock()
        let jlpt = ensureJLPTLoaded()
        let dict = ensureDictLoaded()
        lock.unlock()

        var hits: [UnifiedDictEntry] = []
        var seen = Set<String>()

        if let hit = jlpt[trimmed] {
            seen.insert(trimmed)
            hits.append(UnifiedDictEntry(
                word: trimmed,
                phonetic: hit.phonetic,
                mean: "JLPT N\(hit.level) core vocabulary (offline JLPT index)",
                extraNote: "Reading: \(hit.phonetic)",
                levelBadge: "N\(hit.level)",
                track: .japanese
            ))
        }

        // Exact headword matches first
        for item in dict where hits.count < limit {
            if item.word == trimmed || item.word.lowercased() == q {
                if seen.insert(item.word).inserted {
                    let lvl = jlpt[item.word]?.level
                    hits.append(UnifiedDictEntry(
                        word: item.word,
                        phonetic: item.reading,
                        mean: item.reading.isEmpty ? "Japanese headword" : "Reading: \(item.reading)",
                        extraNote: lvl.map { "JLPT N\($0)" } ?? "Offline jaen lexicon",
                        levelBadge: lvl.map { "N\($0)" },
                        track: .japanese
                    ))
                }
            }
        }

        // Substring fallback if exact matches didn't fill the limit
        for item in dict where hits.count < limit {
            if item.normalized.contains(q) {
                if seen.insert(item.word).inserted {
                    let lvl = jlpt[item.word]?.level
                    hits.append(UnifiedDictEntry(
                        word: item.word,
                        phonetic: item.reading,
                        mean: item.reading.isEmpty ? "Japanese headword" : "Reading: \(item.reading)",
                        extraNote: lvl.map { "JLPT N\($0)" } ?? "Offline jaen lexicon",
                        levelBadge: lvl.map { "N\($0)" },
                        track: .japanese
                    ))
                }
            }
        }
        return hits
    }

    // Port of EasyJapaneseNews.ConjugObj (conjugation.txt POS tags: vs, v5k, v5s, v5r, v1, adj-i, etc.)
    func conjugate(verb query: String) -> ConjugationRuleInfo? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return nil }

        lock.lock()
        let entries = ensureConjugationsLoaded()
        lock.unlock()

        let matched = entries.first(where: { $0.word == q || $0.reading == q })
        let pos = matched?.pos ?? (q.hasSuffix("る") ? "v1" : "v5")
        let reading = matched?.reading ?? ""

        var forms: [(String, String)] = [("Dictionary", q)]
        if pos == "vs" {
            let base = q.hasSuffix("する") ? String(q.dropLast(2)) : q
            forms += [
                ("Masu (Polite)", "\(base)します"),
                ("Negative (Nai)", "\(base)しない"),
                ("Past (Ta)", "\(base)した"),
                ("Te-form", "\(base)して"),
                ("Potential", "\(base)できる"),
                ("Passive", "\(base)される"),
                ("Causative", "\(base)させる"),
                ("Imperative", "\(base)しろ / \(base)せよ")
            ]
        } else if pos.hasPrefix("v1") || q.hasSuffix("る") && pos != "v5r" {
            let stem = q.count > 1 ? String(q.dropLast()) : q
            forms += [
                ("Masu (Polite)", "\(stem)ます"),
                ("Negative (Nai)", "\(stem)ない"),
                ("Past (Ta)", "\(stem)た"),
                ("Te-form", "\(stem)て"),
                ("Potential", "\(stem)られる"),
                ("Passive", "\(stem)られる"),
                ("Causative", "\(stem)させる"),
                ("Volitional", "\(stem)よう")
            ]
        } else {
            let suffix = q.last
            let stem = String(q.dropLast())
            let map: [Character: (i: String, a: String, te: String, e: String, o: String)] = [
                "く": ("き", "か", "いて", "け", "こう"),
                "ぐ": ("ぎ", "が", "いで", "げ", "ごう"),
                "す": ("し", "さ", "して", "せ", "そう"),
                "つ": ("ち", "た", "って", "て", "とう"),
                "ぬ": ("に", "な", "んで", "ね", "のう"),
                "ぶ": ("び", "ば", "んで", "べ", "ぼう"),
                "む": ("み", "ま", "んで", "め", "もう"),
                "る": ("り", "ら", "って", "れ", "ろう"),
                "う": ("い", "わ", "って", "え", "おう")
            ]
            if let s = suffix, let row = map[s] {
                forms += [
                    ("Masu (Polite)", "\(stem)\(row.i)ます"),
                    ("Negative (Nai)", "\(stem)\(row.a)ない"),
                    ("Te-form", "\(stem)\(row.te)"),
                    ("Past (Ta)", "\(stem)\(row.te.replacingOccurrences(of: "て", with: "た").replacingOccurrences(of: "で", with: "だ"))"),
                    ("Potential", "\(stem)\(row.e)る"),
                    ("Passive", "\(stem)\(row.a)れる"),
                    ("Volitional", "\(stem)\(row.o)")
                ]
            }
        }
        let conjugationForms = forms.map { ConjugationForm(name: $0.0, value: $0.1) }
        return ConjugationRuleInfo(dictionaryForm: q, reading: reading, verbClass: pos, forms: conjugationForms)
    }

    // Port of EasyJapaneseNews.JapaneseAnalysisHelper (article JLPT N5-N1 level counts)
    func analyzeArticleJLPTDistribution(text: String) -> [String: Int] {
        guard !text.isEmpty else { return [:] }
        lock.lock()
        let map = ensureJLPTLoaded()
        lock.unlock()
        guard !map.isEmpty else { return [:] }

        var counts: [String: Int] = ["N5": 0, "N4": 0, "N3": 0, "N2": 0, "N1": 0]
        let tagger = NSLinguisticTagger(tagSchemes: [.tokenType], options: 0)
        tagger.string = text
        tagger.enumerateTags(in: NSRange(location: 0, length: text.utf16.count), unit: .word, scheme: .tokenType, options: [.omitPunctuation, .omitWhitespace]) { _, tokenRange, _ in
            let token = (text as NSString).substring(with: tokenRange)
            if let hit = map[token] {
                let key = "N\(hit.level)"
                counts[key, default: 0] += 1
            }
        }
        return counts
    }
}
