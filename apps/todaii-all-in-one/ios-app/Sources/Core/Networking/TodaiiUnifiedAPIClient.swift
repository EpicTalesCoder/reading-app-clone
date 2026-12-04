import Foundation

// Port of AlamofireHelper across all 4 decrypted Todaii binaries:
// - EasyJapaneseNews (easyjapanese.net/api/, jlpt.mazii.net/api/, mazii.net/api/, data.mazii.net/kanji/)
// - EasyChineseNews (api.easychinese.io/api/, api.hanzii.net/api/v2/)
// - EasyKoreanNews (api.todaikorean.com/api/, search.jaemy.net/search/, topik-api.migii.net/resapi/Questions/)
// - EasyEnglishNews (api.todaienglish.com/api/, api.dunno.ai/api/)
// - Shared: pikasmart.com/api, translate.googleapis.com, inputtools.google.com
final class TodaiiUnifiedAPIClient {
    static let shared = TodaiiUnifiedAPIClient()

    static let pikasmartBaseURL = "https://pikasmart.com/api"
    private let session: URLSession

    init(session: URLSession? = nil) {
        if let session = session {
            self.session = session
        } else {
            let cfg = URLSessionConfiguration.default
            cfg.timeoutIntervalForRequest = 16
            cfg.timeoutIntervalForResource = 32
            cfg.httpAdditionalHeaders = [
                "User-Agent": "TodaiiAllInOne-iOS/4.5.7",
                "Accept": "application/json"
            ]
            self.session = URLSession(configuration: cfg)
        }
    }

    private static let posixUTCFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()

    private func futureTimestampString() -> String {
        Self.posixUTCFormatter.string(from: Date().addingTimeInterval(86_400))
    }

    private func postJSON(url: URL, body: [String: Any]) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private func getJSON(url: URL) async throws -> Data {
        let (data, resp) = try await session.data(from: url)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private func apiTopicSlug(for topic: String, track: TodaiiTrack) -> String? {
        let clean = topic.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !clean.isEmpty && clean != "all" else { return nil }
        switch track {
        case .japanese:
            switch clean {
            case "society", "life": return "society_life"
            case "economy": return "economy_business"
            case "culture": return "culture"
            case "education": return "education-learning"
            case "science", "technology": return "health"
            case "world": return "around_the_world"
            default: return clean
            }
        case .chinese:
            switch clean {
            case "life": return "lifestyle"
            default: return clean
            }
        case .korean:
            return clean
        case .english:
            switch clean {
            case "science", "technology": return "science-and-technology"
            case "economy": return "work-and-business"
            case "society": return "politics-and-society"
            case "life": return "lifestyle"
            default: return clean
            }
        }
    }

    private func makeURL(_ string: String, queryItems: [URLQueryItem]? = nil) throws -> URL {
        guard var comps = URLComponents(string: string) else {
            throw URLError(.badURL)
        }
        if let queryItems = queryItems {
            comps.queryItems = queryItems
        }
        guard let url = comps.url else {
            throw URLError(.badURL)
        }
        return url
    }

    // MARK: - News Feed & Search & Detail
    func fetchNews(
        track: TodaiiTrack,
        isDifficult: Bool,
        page: Int = 1,
        topic: String = "",
        source: String = "",
        beforeTimestamp: String? = nil
    ) async throws -> [News] {
        let limit = 20
        let skip = max(0, (page - 1) * limit)
        let mappedTopic = apiTopicSlug(for: topic, track: track)
        var items: [News] = []

        switch track {
        case .japanese:
            if isDifficult {
                let u1 = try makeURL(track.newsBaseURL + "news/list", queryItems: [
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "limit", value: "10"),
                    URLQueryItem(name: "level", value: "1")
                ])
                let u2 = try makeURL(track.newsBaseURL + "news/list", queryItems: [
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "limit", value: "10"),
                    URLQueryItem(name: "level", value: "2")
                ])
                async let d1 = getJSON(url: u1)
                async let d2 = getJSON(url: u2)
                let l1 = (try? await TodaiiAPIParser.parseNewsList(data: d1, track: track, fallbackDifficult: true)) ?? []
                let l2 = (try? await TodaiiAPIParser.parseNewsList(data: d2, track: track, fallbackDifficult: true)) ?? []
                var seen = Set<String>()
                items = (l1 + l2).filter { seen.insert($0.id).inserted }
                    .sorted { ($0.pubDate ?? "") > ($1.pubDate ?? "") }
            }
            if items.isEmpty {
                let url = try makeURL(track.newsBaseURL + "news/list", queryItems: [
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "limit", value: "\(limit)")
                ])
                if let data = try? await getJSON(url: url) {
                    items = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: isDifficult)
                }
            }
            if items.isEmpty {
                let fallbackURL = try makeURL("https://api.easyjapanese.net/api/news/filter")
                let data = try await postJSON(url: fallbackURL, body: ["source": [], "type": "easy", "limit": limit, "skip": skip])
                items = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: isDifficult)
            }

        case .chinese:
            let url = try makeURL(track.newsBaseURL + "news/filter")
            var body: [String: Any] = [
                "timestamp": beforeTimestamp ?? futureTimestampString(),
                "limit": limit,
                "type": isDifficult ? "normal" : "easy"
            ]
            if let t = mappedTopic { body["topic"] = t }
            let data = try await postJSON(url: url, body: body)
            items = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: isDifficult)

        case .korean:
            let url = try makeURL(track.newsBaseURL + "news/filter")
            let body: [String: Any] = [
                "limit": limit,
                "skip": skip,
                "type": isDifficult ? "normal" : "easy"
            ]
            let data = try await postJSON(url: url, body: body)
            items = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: isDifficult)
            if items.isEmpty && isDifficult {
                let retryData = try await postJSON(url: url, body: ["limit": limit, "skip": skip])
                items = TodaiiAPIParser.parseNewsList(data: retryData, track: track, fallbackDifficult: false)
            }

        case .english:
            let url = try makeURL(track.newsBaseURL + "news/filter")
            var body: [String: Any] = [
                "limit": limit,
                "skip": skip,
                "type": isDifficult ? "normal" : "easy"
            ]
            if let t = mappedTopic { body["topic"] = t }
            let data = try await postJSON(url: url, body: body)
            items = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: isDifficult)
        }

        if let t = mappedTopic, !items.isEmpty {
            let cleanTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let filtered = items.filter { item in
                let itemTopic = (item.topic ?? "").lowercased()
                return itemTopic.contains(t.lowercased()) || itemTopic.contains(cleanTopic)
            }
            if !filtered.isEmpty {
                items = filtered
            }
        }

        if !items.isEmpty {
            return items
        }
        throw URLError(.cannotParseResponse)
    }

    func searchNews(track: TodaiiTrack, keyword: String, page: Int = 1) async throws -> [News] {
        let limit = 20
        let skip = max(0, (page - 1) * limit)
        switch track {
        case .japanese:
            let url = try makeURL(track.newsBaseURL + "news/search")
            if let data = try? await postJSON(url: url, body: ["keyword": keyword, "limit": limit, "skip": skip]) {
                let list = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: false)
                if !list.isEmpty { return list }
            }
            let fallbackURL = try makeURL(track.newsBaseURL + "v2/news/by-vocabulary", queryItems: [
                URLQueryItem(name: "keyword", value: keyword)
            ])
            let data = try await getJSON(url: fallbackURL)
            return TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: false)

        case .chinese, .korean, .english:
            let url = try makeURL(track.newsBaseURL + "news/search")
            let data = try await postJSON(url: url, body: ["key": keyword, "limit": limit, "skip": skip])
            return TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: false)
        }
    }

    func fetchNewsDetail(track: TodaiiTrack, id: String, fallbackNews: News? = nil) async throws -> ResultDetail {
        let url: URL
        switch track {
        case .japanese:
            url = try makeURL(track.newsBaseURL + "news/detail", queryItems: [
                URLQueryItem(name: "news_id", value: id),
                URLQueryItem(name: "lang", value: MyUserDefault.shared.userLanguage)
            ])
        case .chinese:
            var pathComps = URLComponents(string: track.newsBaseURL)
            let basePath = pathComps?.path ?? "/api/"
            pathComps?.path = basePath + "detail/" + id
            guard let built = pathComps?.url else { throw URLError(.badURL) }
            url = built
        case .korean, .english:
            url = try makeURL(track.newsBaseURL + "news/detail", queryItems: [
                URLQueryItem(name: "news_id", value: id)
            ])
        }
        let data = try await getJSON(url: url)
        if let parsed = TodaiiAPIParser.parseNewsDetail(data: data, track: track, fallbackNews: fallbackNews) {
            return parsed
        }
        throw URLError(.cannotParseResponse)
    }

    static func effectiveTargetLanguage(for track: TodaiiTrack, requested: String? = nil) -> String {
        let raw = (requested ?? MyUserDefault.shared.userLanguage)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let norm = raw.isEmpty ? "en" : raw
        let src = track.googleTranslateSourceCode.lowercased()
        let low = norm.lowercased()
        if low == src || (src.hasPrefix("zh") && low.hasPrefix("zh")) {
            return track == .english ? "vi" : "en"
        }
        return norm
    }

    static func chunkTextForTranslation(_ text: String, maxLength: Int = 900) -> [String] {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return [] }
        guard cleaned.count > maxLength else { return [cleaned] }

        var chunks: [String] = []
        var current = ""
        let paragraphs = cleaned.components(separatedBy: "\n")
        for para in paragraphs {
            let p = para.trimmingCharacters(in: .whitespacesAndNewlines)
            if p.isEmpty { continue }
            if p.count <= maxLength {
                let candidate = current.isEmpty ? p : current + "\n" + p
                if candidate.count <= maxLength {
                    current = candidate
                } else {
                    if !current.isEmpty { chunks.append(current) }
                    current = p
                }
            } else {
                if !current.isEmpty {
                    chunks.append(current)
                    current = ""
                }
                var piece = ""
                for ch in p {
                    piece.append(ch)
                    if piece.count >= maxLength || ((ch == "。" || ch == "." || ch == "!" || ch == "?") && piece.count >= maxLength / 2) {
                        chunks.append(piece.trimmingCharacters(in: .whitespacesAndNewlines))
                        piece = ""
                    }
                }
                if !piece.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    chunks.append(piece.trimmingCharacters(in: .whitespacesAndNewlines))
                }
            }
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks
    }

    static func parseGoogleTranslateResponse(data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) else { return nil }
        if let strArr = json as? [String] {
            let joined = strArr.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            return joined.isEmpty ? nil : joined
        }
        if let arr = json as? [Any] {
            if let first = arr.first as? [Any] {
                if first.first is [Any] {
                    let text = first.compactMap { ($0 as? [Any])?.first as? String }.joined()
                    return text.isEmpty ? nil : text
                }
                let lines = arr.compactMap { ($0 as? [Any])?.first as? String }
                if !lines.isEmpty {
                    return lines.joined(separator: " ")
                }
            }
        }
        if let dict = json as? [String: Any],
           let resp = dict["responseData"] as? [String: Any],
           let txt = resp["translatedText"] as? String {
            let trimmed = txt.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }

    private func formPercentEncoded(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }

    private func postTranslateForm(url: URL, queryText: String) async -> String? {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 16_1_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.1 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        req.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        req.httpBody = "q=\(formPercentEncoded(queryText))".data(using: .utf8)
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            return nil
        }
        return Self.parseGoogleTranslateResponse(data: data)
    }

    // MARK: - Unified Dictionary (Word, Kanji/Hanzi, Grammar, Examples)
    func searchDictionary(query: String, track: TodaiiTrack) async -> [UnifiedDictEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let cleanQuery = String(trimmed.prefix(64))
        let offlineHits = OfflineLookupCoordinator.shared.searchOffline(query: cleanQuery, track: track)
        let targetLang = Self.effectiveTargetLanguage(for: track)

        switch track {
        case .japanese:
            if let remote = await fetchMaziiDictionary(query: cleanQuery, targetLang: targetLang), !remote.isEmpty {
                return remote
            }
            if !offlineHits.isEmpty {
                return offlineHits
            }

        case .english:
            let isSingleWord = cleanQuery.range(of: #"^[A-Za-z][A-Za-z'\-]{0,40}$"#, options: .regularExpression) != nil
            var remoteEntries: [UnifiedDictEntry] = []
            if isSingleWord {
                remoteEntries = await fetchEnglishDictionaryAPI(word: cleanQuery)
            }
            if targetLang != "en" || remoteEntries.isEmpty {
                if let translated = try? await googleTranslate(text: cleanQuery, track: .english, targetLang: targetLang),
                   !translated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    if let first = remoteEntries.first {
                        let combinedMean = "\(translated)\n(\(first.mean))"
                        return [UnifiedDictEntry(
                            word: first.word,
                            phonetic: first.phonetic,
                            mean: combinedMean,
                            extraNote: first.extraNote,
                            levelBadge: first.levelBadge,
                            examples: first.examples,
                            track: .english
                        )] + Array(remoteEntries.dropFirst())
                    }
                    return [UnifiedDictEntry(
                        word: cleanQuery,
                        phonetic: offlineHits.first?.phonetic ?? "",
                        mean: translated,
                        extraNote: "Google Translate (\(targetLang))",
                        levelBadge: offlineHits.first?.levelBadge,
                        track: .english
                    )]
                }
            }
            if !remoteEntries.isEmpty {
                return remoteEntries
            }

        case .chinese, .korean:
            if let translated = try? await googleTranslate(text: cleanQuery, track: track, targetLang: targetLang),
               !translated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if let first = offlineHits.first {
                    let combinedMean = first.mean.isEmpty ? translated : "\(translated)\n(\(first.mean))"
                    return [UnifiedDictEntry(
                        word: first.word,
                        phonetic: first.phonetic,
                        mean: combinedMean,
                        extraNote: first.extraNote,
                        levelBadge: first.levelBadge,
                        examples: first.examples,
                        track: track
                    )] + Array(offlineHits.dropFirst())
                }
                return [UnifiedDictEntry(
                    word: cleanQuery,
                    phonetic: "",
                    mean: translated,
                    extraNote: "Google Translate (\(targetLang))",
                    track: track
                )]
            }
        }

        if !offlineHits.isEmpty {
            return offlineHits
        }
        if let translated = try? await googleTranslate(text: cleanQuery, track: track, targetLang: targetLang),
           !translated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return [UnifiedDictEntry(
                word: cleanQuery,
                phonetic: "",
                mean: translated,
                extraNote: "Google Translate (\(targetLang))",
                track: track
            )]
        }
        return []
    }

    private func fetchMaziiDictionary(query: String, targetLang: String) async -> [UnifiedDictEntry]? {
        guard let url = try? makeURL("https://mazii.net/api/search") else { return nil }
        let dictCode = targetLang.lowercased().hasPrefix("vi") ? "javi" : "jaen"
        let payload: [String: Any] = [
            "dict": dictCode,
            "type": "word",
            "query": query,
            "page": 1,
            "limit": 10
        ]
        guard let data = try? await postJSON(url: url, body: payload),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawList = obj["data"] as? [[String: Any]] else {
            return nil
        }

        var out: [UnifiedDictEntry] = []
        for item in rawList {
            let word = (item["word"] as? String) ?? ""
            guard !word.isEmpty else { continue }
            let phonetic = (item["phonetic"] as? String) ?? ""
            var mean = (item["short_mean"] as? String) ?? ""
            if mean.isEmpty,
               let means = item["means"] as? [[String: Any]],
               let firstMean = means.first?["mean"] as? String {
                mean = firstMean
            }
            let level = (item["level"] as? [String])?.first
            let han = (item["han"] as? String) ?? ""
            var examples: [String] = []
            if let means = item["means"] as? [[String: Any]],
               let exList = means.first?["examples"] as? [[String: Any]] {
                for ex in exList.prefix(2) {
                    if let c = ex["content"] as? String, let m = ex["mean"] as? String {
                        examples.append("\(c) — \(m)")
                    }
                }
            }
            out.append(UnifiedDictEntry(
                word: word,
                phonetic: phonetic,
                mean: mean,
                extraNote: han,
                levelBadge: level,
                examples: examples,
                track: .japanese
            ))
        }
        return out
    }

    private func fetchEnglishDictionaryAPI(word: String) async -> [UnifiedDictEntry] {
        guard var comps = URLComponents(string: "https://api.dictionaryapi.dev") else { return [] }
        comps.path = "/api/v2/entries/en/\(word.lowercased())"
        guard let url = comps.url,
              let data = try? await getJSON(url: url),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }

        var out: [UnifiedDictEntry] = []
        for item in arr.prefix(3) {
            let headword = (item["word"] as? String) ?? word
            var phonetic = (item["phonetic"] as? String) ?? ""
            if phonetic.isEmpty, let phonetics = item["phonetics"] as? [[String: Any]] {
                phonetic = phonetics.compactMap { $0["text"] as? String }.first(where: { !$0.isEmpty }) ?? ""
            }
            var lines: [String] = []
            var posNote = ""
            if let meanings = item["meanings"] as? [[String: Any]] {
                for m in meanings.prefix(2) {
                    let pos = (m["partOfSpeech"] as? String) ?? ""
                    if posNote.isEmpty { posNote = pos }
                    if let defs = m["definitions"] as? [[String: Any]],
                       let defText = defs.first?["definition"] as? String {
                        lines.append(pos.isEmpty ? defText : "[\(pos)] \(defText)")
                    }
                }
            }
            if !lines.isEmpty {
                out.append(UnifiedDictEntry(
                    word: headword,
                    phonetic: phonetic,
                    mean: lines.joined(separator: "\n"),
                    extraNote: posNote,
                    track: .english
                ))
            }
        }
        return out
    }

    // MARK: - Google Translate & Handwriting
    func googleTranslate(text: String, track: TodaiiTrack, targetLang: String? = nil) async throws -> String {
        let sl = track.googleTranslateSourceCode
        let tl = Self.effectiveTargetLanguage(for: track, requested: targetLang)
        let chunks = Self.chunkTextForTranslation(text, maxLength: 900)
        guard !chunks.isEmpty else { return "" }

        var translatedChunks: [String] = []
        for chunk in chunks {
            if let c5URL = try? makeURL("https://clients5.google.com/translate_a/t", queryItems: [
                URLQueryItem(name: "client", value: "dict-chrome-ex"),
                URLQueryItem(name: "sl", value: sl),
                URLQueryItem(name: "tl", value: tl)
            ]),
               let res = await postTranslateForm(url: c5URL, queryText: chunk) {
                translatedChunks.append(res)
                continue
            }

            if let gtxURL = try? makeURL("https://translate.googleapis.com/translate_a/single", queryItems: [
                URLQueryItem(name: "client", value: "gtx"),
                URLQueryItem(name: "sl", value: sl),
                URLQueryItem(name: "tl", value: tl),
                URLQueryItem(name: "dt", value: "t")
            ]),
               let res = await postTranslateForm(url: gtxURL, queryText: chunk) {
                translatedChunks.append(res)
                continue
            }

            if chunk.count <= 450,
               let mmURL = try? makeURL("https://api.mymemory.translated.net/get", queryItems: [
                   URLQueryItem(name: "q", value: chunk),
                   URLQueryItem(name: "langpair", value: "\(sl)|\(tl)")
               ]),
               let (mmData, mmResp) = try? await session.data(from: mmURL),
               let mmHttp = mmResp as? HTTPURLResponse,
               (200...299).contains(mmHttp.statusCode),
               let res = Self.parseGoogleTranslateResponse(data: mmData) {
                translatedChunks.append(res)
                continue
            }
        }

        guard !translatedChunks.isEmpty else {
            throw URLError(.cannotLoadFromNetwork)
        }
        return translatedChunks.joined(separator: "\n\n")
    }

    func recognizeHandwriting(strokes: [[[Int]]], track: TodaiiTrack) async throws -> [String] {
        guard let itc = track.handwritingITC, let lang = track.handwritingLanguageCode else {
            return []
        }
        let url = try makeURL("https://inputtools.google.com/request", queryItems: [
            URLQueryItem(name: "itc", value: itc),
            URLQueryItem(name: "app", value: "translate")
        ])
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "options": "enable_pre_space",
            "requests": [[
                "writing_guide": ["writing_area_width": 320, "writing_area_height": 220],
                "ink": strokes,
                "language": lang
            ]]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, _) = try await session.data(for: req)
        if let json = try JSONSerialization.jsonObject(with: data) as? [Any],
           json.count >= 2,
           let outer = json[1] as? [Any],
           let first = outer.first as? [Any],
           first.count >= 2,
           let candidates = first[1] as? [String] {
            return candidates
        }
        return []
    }

    // MARK: - Video & Podcast (pikasmart + RSS)
    func fetchVideos(track: TodaiiTrack, page: Int = 1, keyword: String? = nil) async throws -> [Song] {
        let ep = (keyword?.isEmpty == false) ? "/Songs/searchJapaneseVoice" : "/Songs/listnew"
        var items = [
            URLQueryItem(name: "language_code", value: track.pikasmartLanguageCode),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "20")
        ]
        if let kw = keyword, !kw.isEmpty {
            items.append(URLQueryItem(name: "keyword", value: kw))
        }
        let url = try makeURL(Self.pikasmartBaseURL + ep, queryItems: items)
        let (data, _) = try await session.data(from: url)
        return (try JSONDecoder().decode(ListSong.self, from: data)).Song ?? []
    }

    func fetchVideoSentences(songId: Int) async throws -> [SongSentenceItem] {
        let url = try makeURL(Self.pikasmartBaseURL + "/SongSentences/getSentenceLyricVoice", queryItems: [
            URLQueryItem(name: "song_id", value: "\(songId)")
        ])
        let (data, _) = try await session.data(from: url)
        return (try JSONDecoder().decode(SongSentences.self, from: data)).Data ?? []
    }

    func fetchPodcastEpisodes(rssURL: String) async throws -> [PodcastEpisode] {
        guard let url = URL(string: rssURL) else { throw URLError(.badURL) }
        let (data, _) = try await session.data(from: url)
        return RSSFeedParser().parse(data: data)
    }

    // MARK: - Auth
    func login(track: TodaiiTrack, email: String, password: String) async throws -> APIAuthResult {
        let path = (track == .korean || track == .english) ? "auth/login" : "user/login"
        let url = try makeURL(track.newsBaseURL + path)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["email": email, "password": password])
        let (data, _) = try await session.data(for: req)
        return try JSONDecoder().decode(APIAuthResult.self, from: data)
    }
}

final class RSSFeedParser: NSObject, XMLParserDelegate {
    private var episodes: [PodcastEpisode] = []
    private var inItem = false
    private var cur = ""
    private var t = "", d = "", dur = "", link = ""

    func parse(data: Data) -> [PodcastEpisode] {
        episodes = []
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
        return episodes
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        cur = elementName
        if elementName == "item" {
            inItem = true
            t = ""
            d = ""
            dur = ""
            link = ""
        } else if inItem && elementName == "enclosure", let url = attributeDict["url"] {
            link = url
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard inItem else { return }
        switch cur {
        case "title": t += string
        case "description", "itunes:summary": d += string
        case "itunes:duration": dur += string
        case "link": if link.isEmpty { link += string }
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "item" && inItem {
            inItem = false
            let cleanedSummary = d.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            episodes.append(PodcastEpisode(
                title: t.trimmingCharacters(in: .whitespacesAndNewlines),
                summary: cleanedSummary,
                duration: dur.trimmingCharacters(in: .whitespacesAndNewlines),
                link: link.trimmingCharacters(in: .whitespacesAndNewlines)
            ))
        }
    }
}
