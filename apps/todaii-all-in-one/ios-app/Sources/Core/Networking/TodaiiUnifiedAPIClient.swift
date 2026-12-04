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
                var c1 = URLComponents(string: track.newsBaseURL + "news/list")!
                c1.queryItems = [URLQueryItem(name: "page", value: "\(page)"), URLQueryItem(name: "limit", value: "10"), URLQueryItem(name: "level", value: "1")]
                var c2 = URLComponents(string: track.newsBaseURL + "news/list")!
                c2.queryItems = [URLQueryItem(name: "page", value: "\(page)"), URLQueryItem(name: "limit", value: "10"), URLQueryItem(name: "level", value: "2")]
                async let d1 = getJSON(url: c1.url!)
                async let d2 = getJSON(url: c2.url!)
                let l1 = (try? await TodaiiAPIParser.parseNewsList(data: d1, track: track, fallbackDifficult: true)) ?? []
                let l2 = (try? await TodaiiAPIParser.parseNewsList(data: d2, track: track, fallbackDifficult: true)) ?? []
                var seen = Set<String>()
                items = (l1 + l2).filter { seen.insert($0.id).inserted }
                    .sorted { ($0.pubDate ?? "") > ($1.pubDate ?? "") }
            }
            if items.isEmpty {
                var comps = URLComponents(string: track.newsBaseURL + "news/list")!
                comps.queryItems = [
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                if let data = try? await getJSON(url: comps.url!) {
                    items = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: isDifficult)
                }
            }
            if items.isEmpty {
                let fallbackURL = URL(string: "https://api.easyjapanese.net/api/news/filter")!
                let data = try await postJSON(url: fallbackURL, body: ["source": [], "type": "easy", "limit": limit, "skip": skip])
                items = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: isDifficult)
            }

        case .chinese:
            let url = URL(string: track.newsBaseURL + "news/filter")!
            var body: [String: Any] = [
                "timestamp": beforeTimestamp ?? futureTimestampString(),
                "limit": limit,
                "type": isDifficult ? "normal" : "easy"
            ]
            if let t = mappedTopic { body["topic"] = t }
            let data = try await postJSON(url: url, body: body)
            items = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: isDifficult)

        case .korean:
            let url = URL(string: track.newsBaseURL + "news/filter")!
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
            let url = URL(string: track.newsBaseURL + "news/filter")!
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
            let url = URL(string: track.newsBaseURL + "news/search")!
            if let data = try? await postJSON(url: url, body: ["keyword": keyword, "limit": limit, "skip": skip]) {
                let list = TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: false)
                if !list.isEmpty { return list }
            }
            let enc = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
            let fallbackURL = URL(string: track.newsBaseURL + "v2/news/by-vocabulary?keyword=\(enc)")!
            let data = try await getJSON(url: fallbackURL)
            return TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: false)

        case .chinese, .korean, .english:
            let url = URL(string: track.newsBaseURL + "news/search")!
            let data = try await postJSON(url: url, body: ["key": keyword, "limit": limit, "skip": skip])
            return TodaiiAPIParser.parseNewsList(data: data, track: track, fallbackDifficult: false)
        }
    }

    func fetchNewsDetail(track: TodaiiTrack, id: String, fallbackNews: News? = nil) async throws -> ResultDetail {
        let url: URL
        switch track {
        case .japanese:
            var comps = URLComponents(string: track.newsBaseURL + "news/detail")!
            comps.queryItems = [
                URLQueryItem(name: "news_id", value: id),
                URLQueryItem(name: "lang", value: MyUserDefault.shared.userLanguage)
            ]
            url = comps.url!
        case .chinese:
            let enc = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
            url = URL(string: track.newsBaseURL + "detail/\(enc)")!
        case .korean, .english:
            var comps = URLComponents(string: track.newsBaseURL + "news/detail")!
            comps.queryItems = [URLQueryItem(name: "news_id", value: id)]
            url = comps.url!
        }
        let data = try await getJSON(url: url)
        if let parsed = TodaiiAPIParser.parseNewsDetail(data: data, track: track, fallbackNews: fallbackNews) {
            return parsed
        }
        throw URLError(.cannotParseResponse)
    }

    // MARK: - Unified Dictionary (Word, Kanji/Hanzi, Grammar, Examples)
    func searchDictionary(query: String, track: TodaiiTrack) async -> [UnifiedDictEntry] {
        let offlineHits = OfflineLookupCoordinator.shared.searchOffline(query: query, track: track)
        let qEnc = query.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? query

        do {
            let url: URL
            switch track {
            case .japanese:
                url = URL(string: "https://mazii.net/api/search/word/v3?query=\(qEnc)&dict=jaen&limit=20")!
            case .chinese:
                url = URL(string: "https://api.hanzii.net/api/v2/search/cnvi/\(qEnc)?type=word&limit=20")!
            case .korean:
                url = URL(string: "https://search.jaemy.net/search/kovi/\(qEnc)?type=word&limit=20")!
            case .english:
                url = URL(string: "https://api.dunno.ai/api/search/e_vien/\(qEnc)?limit=20")!
            }
            let (data, _) = try await session.data(from: url)
            let remote = parseGenericDictPayload(data: data, track: track)
            if !remote.isEmpty {
                return remote
            }
        } catch {
            // Fall through cleanly to offline index
        }
        return offlineHits
    }

    private func parseGenericDictPayload(data: Data, track: TodaiiTrack) -> [UnifiedDictEntry] {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let rawList = (obj["data"] as? [[String: Any]]) ?? (obj["result"] as? [[String: Any]]) ?? []
        var out: [UnifiedDictEntry] = []
        for item in rawList {
            let word = (item["word"] as? String) ?? (item["kanji"] as? String) ?? ""
            guard !word.isEmpty else { continue }
            let phonetic = (item["phonetic"] as? String)
                ?? (item["pinyin"] as? String)
                ?? (item["romaja"] as? String)
                ?? (item["pronunciation"] as? String)
                ?? ""
            let mean: String
            if let m = item["mean"] as? String {
                mean = m
            } else if let means = item["means"] as? [[String: Any]],
                      let firstMean = means.first?["mean"] as? String {
                mean = firstMean
            } else if let content = item["content"] as? [[String: Any]],
                      let firstM = content.first?["mean"] as? String {
                mean = firstM
            } else {
                mean = ""
            }
            let note = (item["hanviet"] as? String) ?? (item["kind"] as? String) ?? ""
            out.append(UnifiedDictEntry(word: word, phonetic: phonetic, mean: mean, extraNote: note, track: track))
        }
        return out
    }

    // MARK: - Google Translate & Handwriting
    func googleTranslate(text: String, track: TodaiiTrack, targetLang: String? = nil) async throws -> String {
        let tl = targetLang ?? MyUserDefault.shared.userLanguage
        var comps = URLComponents(string: "https://translate.googleapis.com/translate_a/single")!
        comps.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: track.googleTranslateSourceCode),
            URLQueryItem(name: "tl", value: tl),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "q", value: text)
        ]
        let (data, _) = try await session.data(from: comps.url!)
        guard let arr = try JSONSerialization.jsonObject(with: data) as? [Any],
              let sentences = arr.first as? [Any] else {
            return ""
        }
        return sentences.compactMap { ($0 as? [Any])?.first as? String }.joined()
    }

    func recognizeHandwriting(strokes: [[[Int]]], track: TodaiiTrack) async throws -> [String] {
        guard let itc = track.handwritingITC, let lang = track.handwritingLanguageCode else {
            return []
        }
        let url = URL(string: "https://inputtools.google.com/request?itc=\(itc)&app=translate")!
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
        var comps = URLComponents(string: Self.pikasmartBaseURL + ep)!
        var items = [
            URLQueryItem(name: "language_code", value: track.pikasmartLanguageCode),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "20")
        ]
        if let kw = keyword, !kw.isEmpty {
            items.append(URLQueryItem(name: "keyword", value: kw))
        }
        comps.queryItems = items
        let (data, _) = try await session.data(from: comps.url!)
        return (try JSONDecoder().decode(ListSong.self, from: data)).Song ?? []
    }

    func fetchVideoSentences(songId: Int) async throws -> [SongSentenceItem] {
        var comps = URLComponents(string: Self.pikasmartBaseURL + "/SongSentences/getSentenceLyricVoice")!
        comps.queryItems = [URLQueryItem(name: "song_id", value: "\(songId)")]
        let (data, _) = try await session.data(from: comps.url!)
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
        var req = URLRequest(url: URL(string: track.newsBaseURL + path)!)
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
