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

    // MARK: - News Feed & Search & Detail
    func fetchNews(track: TodaiiTrack, isDifficult: Bool, page: Int = 1, topic: String = "", source: String = "") async throws -> [News] {
        var comps = URLComponents(string: track.newsBaseURL + "news/filter")!
        var items: [URLQueryItem] = [
            URLQueryItem(name: "type", value: isDifficult ? "difficult" : "easy"),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "20")
        ]
        if !topic.isEmpty && topic != "All" { items.append(URLQueryItem(name: "topic", value: topic)) }
        if !source.isEmpty && source != "All" { items.append(URLQueryItem(name: "source", value: source)) }
        comps.queryItems = items

        let (data, _) = try await session.data(from: comps.url!)
        if let wrapped = try? JSONDecoder().decode(NewsListResponse.self, from: data) {
            let list = wrapped.results ?? wrapped.data ?? []
            if !list.isEmpty { return list }
        }
        if let arr = try? JSONDecoder().decode([News].self, from: data), !arr.isEmpty {
            return arr
        }
        throw URLError(.cannotParseResponse)
    }

    func searchNews(track: TodaiiTrack, keyword: String, page: Int = 1) async throws -> [News] {
        var comps = URLComponents(string: track.newsBaseURL + "news/search")!
        comps.queryItems = [
            URLQueryItem(name: "keyword", value: keyword),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "20")
        ]
        let (data, _) = try await session.data(from: comps.url!)
        if let wrapped = try? JSONDecoder().decode(NewsListResponse.self, from: data) {
            return wrapped.results ?? wrapped.data ?? []
        }
        return (try? JSONDecoder().decode([News].self, from: data)) ?? []
    }

    func fetchNewsDetail(track: TodaiiTrack, id: String) async throws -> ResultDetail {
        let url: URL
        switch track {
        case .japanese, .chinese:
            let enc = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
            let path = track == .japanese ? "news/detail/\(enc)" : "detail/\(enc)"
            url = URL(string: track.newsBaseURL + path)!
        case .korean, .english:
            var comps = URLComponents(string: track.newsBaseURL + "news/detail")!
            comps.queryItems = [URLQueryItem(name: "id", value: id)]
            url = comps.url!
        }
        let (data, _) = try await session.data(from: url)
        if let wrapped = try? JSONDecoder().decode(NewsDetailResponse.self, from: data),
           let detail = wrapped.result ?? wrapped.data {
            return detail
        }
        return try JSONDecoder().decode(ResultDetail.self, from: data)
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
