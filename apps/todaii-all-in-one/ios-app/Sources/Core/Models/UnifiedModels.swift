import Foundation

// Port of News, ResultDetail, DictWord, JLPTData, Song, Podcast models across all 4 IPAs
// Evidence: CoreData 23.mom (Japanese), 14.mom (Chinese/Korean), 15.mom (English)

extension String {
    var todaiiPlainText: String {
        var s = self
        if let rtRegex = try? NSRegularExpression(pattern: "<rt[^>]*>.*?</rt>", options: [.caseInsensitive, .dotMatchesLineSeparators]) {
            s = rtRegex.stringByReplacingMatches(in: s, options: [], range: NSRange(s.startIndex..., in: s), withTemplate: "")
        }
        if let tagRegex = try? NSRegularExpression(pattern: "<[^>]+>", options: [.dotMatchesLineSeparators]) {
            s = tagRegex.stringByReplacingMatches(in: s, options: [], range: NSRange(s.startIndex..., in: s), withTemplate: "")
        }
        let entities: [(String, String)] = [
            ("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"),
            ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"),
            ("&ldquo;", "“"), ("&rdquo;", "”"), ("&lsquo;", "‘"), ("&rsquo;", "’"),
            ("&mdash;", "—"), ("&ndash;", "–"), ("&hellip;", "…")
        ]
        for (entity, replacement) in entities {
            s = s.replacingOccurrences(of: entity, with: replacement)
        }
        if let numRegex = try? NSRegularExpression(pattern: "&#(x?[0-9A-Fa-f]+);", options: []) {
            let ns = s as NSString
            let matches = numRegex.matches(in: s, options: [], range: NSRange(location: 0, length: ns.length))
            if !matches.isEmpty {
                var out = s
                for m in matches.reversed() {
                    let token = ns.substring(with: m.range(at: 1))
                    let scalarVal: UInt32? = token.hasPrefix("x") || token.hasPrefix("X")
                        ? UInt32(token.dropFirst(), radix: 16)
                        : UInt32(token, radix: 10)
                    if let v = scalarVal, let u = UnicodeScalar(v), let r = Range(m.range, in: out) {
                        out.replaceSubrange(r, with: String(Character(u)))
                    }
                }
                s = out
            }
        }
        return s
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct News: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let desc: String
    let image: String?
    let audio: String?
    let video: String?
    let pubDate: String?
    let sourceName: String?
    let level: String?
    let topic: String?
    let isDifficult: Bool
    let rawTitleHTML: String?
    let bodyHTML: String?
    let textmoreHTML: String?
    let link: String?
    let cursorKey: String?

    enum CodingKeys: String, CodingKey {
        case id, _id, news_id, title, desc, description, image, audio, video, pubDate, date, source, nameLink, level, topic, type
        case rawTitleHTML, bodyHTML, textmoreHTML, link, cursorKey
    }

    init(
        id: String,
        title: String,
        desc: String,
        image: String? = nil,
        audio: String? = nil,
        video: String? = nil,
        pubDate: String? = nil,
        sourceName: String? = nil,
        level: String? = nil,
        topic: String? = nil,
        isDifficult: Bool = false,
        rawTitleHTML: String? = nil,
        bodyHTML: String? = nil,
        textmoreHTML: String? = nil,
        link: String? = nil,
        cursorKey: String? = nil
    ) {
        self.id = id
        self.title = title
        self.desc = desc
        self.image = image
        self.audio = audio
        self.video = video
        self.pubDate = pubDate
        self.sourceName = sourceName
        self.level = level
        self.topic = topic
        self.isDifficult = isDifficult
        self.rawTitleHTML = rawTitleHTML
        self.bodyHTML = bodyHTML
        self.textmoreHTML = textmoreHTML
        self.link = link
        self.cursorKey = cursorKey
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let s = try? c.decode(String.self, forKey: .id) { id = s }
        else if let i = try? c.decode(Int.self, forKey: .id) { id = "\(i)" }
        else if let s = try? c.decode(String.self, forKey: ._id) { id = s }
        else if let s = try? c.decode(String.self, forKey: .news_id) { id = s }
        else { id = UUID().uuidString }

        let decodedTitle = (try? c.decode(String.self, forKey: .title)) ?? ""
        title = decodedTitle.todaiiPlainText
        desc = ((try? c.decode(String.self, forKey: .desc)) ?? (try? c.decode(String.self, forKey: .description)) ?? "").todaiiPlainText
        image = try? c.decode(String.self, forKey: .image)
        audio = try? c.decode(String.self, forKey: .audio)
        video = try? c.decode(String.self, forKey: .video)
        pubDate = (try? c.decode(String.self, forKey: .pubDate)) ?? (try? c.decode(String.self, forKey: .date))
        sourceName = (try? c.decode(String.self, forKey: .nameLink)) ?? (try? c.decode(String.self, forKey: .source))
        if let s = try? c.decode(String.self, forKey: .level) {
            level = s
        } else if let i = try? c.decode(Int.self, forKey: .level) {
            level = "N\(i)"
        } else {
            level = nil
        }
        topic = try? c.decode(String.self, forKey: .topic)
        let rawType = (try? c.decode(String.self, forKey: .type)) ?? ""
        isDifficult = rawType.lowercased() == "normal" || rawType.lowercased().contains("difficult") || rawType.lowercased().contains("hard")
        rawTitleHTML = (try? c.decode(String.self, forKey: .rawTitleHTML)) ?? (decodedTitle.contains("<") ? decodedTitle : nil)
        bodyHTML = try? c.decode(String.self, forKey: .bodyHTML)
        textmoreHTML = try? c.decode(String.self, forKey: .textmoreHTML)
        link = try? c.decode(String.self, forKey: .link)
        cursorKey = try? c.decode(String.self, forKey: .cursorKey)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(desc, forKey: .desc)
        try c.encodeIfPresent(image, forKey: .image)
        try c.encodeIfPresent(audio, forKey: .audio)
        try c.encodeIfPresent(video, forKey: .video)
        try c.encodeIfPresent(pubDate, forKey: .pubDate)
        try c.encodeIfPresent(sourceName, forKey: .source)
        try c.encodeIfPresent(level, forKey: .level)
        try c.encodeIfPresent(topic, forKey: .topic)
        try c.encode(isDifficult ? "difficult" : "easy", forKey: .type)
        try c.encodeIfPresent(rawTitleHTML, forKey: .rawTitleHTML)
        try c.encodeIfPresent(bodyHTML, forKey: .bodyHTML)
        try c.encodeIfPresent(textmoreHTML, forKey: .textmoreHTML)
        try c.encodeIfPresent(link, forKey: .link)
        try c.encodeIfPresent(cursorKey, forKey: .cursorKey)
    }
}

struct NewsListResponse: Codable {
    let status: Int?
    let results: [News]?
    let data: [News]?
}

struct ResultDetail: Codable {
    let id: String
    let title: String
    let desc: String
    let textbody: String
    let textmore: String
    let audio: String?
    let video: String?
    let image: String?
    let sourceName: String?
    let pubDate: String?
    let link: String?
    let level: String?
    let levelBreakdown: [String: Int]

    enum CodingKeys: String, CodingKey {
        case id, _id, title, desc, description, content, textbody, body, textmore, audio, video, image, nameLink, source, pubDate, link, level
    }

    init(
        id: String,
        title: String,
        desc: String,
        textbody: String,
        textmore: String = "",
        audio: String? = nil,
        video: String? = nil,
        image: String? = nil,
        sourceName: String? = nil,
        pubDate: String? = nil,
        link: String? = nil,
        level: String? = nil,
        levelBreakdown: [String: Int] = [:]
    ) {
        self.id = id
        self.title = title
        self.desc = desc
        self.textbody = textbody
        self.textmore = textmore
        self.audio = audio
        self.video = video
        self.image = image
        self.sourceName = sourceName
        self.pubDate = pubDate
        self.link = link
        self.level = level
        self.levelBreakdown = levelBreakdown
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let s = try? c.decode(String.self, forKey: .id) { id = s }
        else if let i = try? c.decode(Int.self, forKey: .id) { id = "\(i)" }
        else if let s = try? c.decode(String.self, forKey: ._id) { id = s }
        else { id = "" }

        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        desc = (try? c.decode(String.self, forKey: .desc)) ?? (try? c.decode(String.self, forKey: .description)) ?? ""
        textbody = (try? c.decode(String.self, forKey: .textbody))
            ?? (try? c.decode(String.self, forKey: .body))
            ?? (try? c.decode(String.self, forKey: .content))
            ?? desc
        textmore = (try? c.decode(String.self, forKey: .textmore)) ?? ""
        audio = try? c.decode(String.self, forKey: .audio)
        video = try? c.decode(String.self, forKey: .video)
        image = try? c.decode(String.self, forKey: .image)
        sourceName = (try? c.decode(String.self, forKey: .nameLink)) ?? (try? c.decode(String.self, forKey: .source))
        pubDate = try? c.decode(String.self, forKey: .pubDate)
        link = try? c.decode(String.self, forKey: .link)
        level = try? c.decode(String.self, forKey: .level)
        levelBreakdown = [:]
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(desc, forKey: .desc)
        try c.encode(textbody, forKey: .textbody)
        try c.encode(textmore, forKey: .textmore)
        try c.encodeIfPresent(audio, forKey: .audio)
        try c.encodeIfPresent(video, forKey: .video)
        try c.encodeIfPresent(image, forKey: .image)
        try c.encodeIfPresent(sourceName, forKey: .source)
        try c.encodeIfPresent(pubDate, forKey: .pubDate)
        try c.encodeIfPresent(link, forKey: .link)
        try c.encodeIfPresent(level, forKey: .level)
    }
}

struct NewsDetailResponse: Codable {
    let result: ResultDetail?
    let data: ResultDetail?
}

struct UnifiedDictEntry: Codable, Equatable {
    let word: String
    let phonetic: String
    let mean: String
    let extraNote: String
    let levelBadge: String?
    let examples: [String]
    let track: TodaiiTrack

    init(
        word: String,
        phonetic: String,
        mean: String,
        extraNote: String = "",
        levelBadge: String? = nil,
        examples: [String] = [],
        track: TodaiiTrack
    ) {
        self.word = word
        self.phonetic = phonetic
        self.mean = mean
        self.extraNote = extraNote
        self.levelBadge = levelBadge
        self.examples = examples
        self.track = track
    }
}

struct KanjiDecompositionInfo: Codable, Equatable {
    let character: String
    let reading: String
    let hanVietOrMeaning: String
    let strokeCount: Int
    let radical: String
    let components: [String]
}

struct ConjugationForm: Equatable {
    let name: String
    let value: String
}

struct ConjugationRuleInfo: Equatable {
    let dictionaryForm: String
    let reading: String
    let verbClass: String
    let forms: [ConjugationForm]
}

struct DictGrammarItem: Codable {
    let structName: String
    let level: String?
    let meaning: String
    let explain: String
}

struct Song: Codable {
    let id: Int
    let title: String
    let youtubeId: String?
    let thumb: String?
    let duration: String?

    enum CodingKeys: String, CodingKey {
        case id, song_id, title, name, youtubeId, video_id, thumb, image, duration
    }

    init(id: Int, title: String, youtubeId: String? = nil, thumb: String? = nil, duration: String? = nil) {
        self.id = id
        self.title = title
        self.youtubeId = youtubeId
        self.thumb = thumb
        self.duration = duration
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(Int.self, forKey: .id)) ?? (try? c.decode(Int.self, forKey: .song_id)) ?? 0
        title = (try? c.decode(String.self, forKey: .title)) ?? (try? c.decode(String.self, forKey: .name)) ?? "Video Lesson"
        youtubeId = (try? c.decode(String.self, forKey: .youtubeId)) ?? (try? c.decode(String.self, forKey: .video_id))
        thumb = (try? c.decode(String.self, forKey: .thumb)) ?? (try? c.decode(String.self, forKey: .image))
        duration = try? c.decode(String.self, forKey: .duration)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encodeIfPresent(youtubeId, forKey: .youtubeId)
        try c.encodeIfPresent(thumb, forKey: .thumb)
        try c.encodeIfPresent(duration, forKey: .duration)
    }
}

struct ListSong: Codable {
    let Song: [Song]?
}

struct SongSentenceItem: Codable {
    let text: String
    let mean: String?
    let startTime: Double?

    enum CodingKeys: String, CodingKey {
        case text, content, sentence, mean, translate, startTime, start_time
    }

    init(text: String, mean: String? = nil, startTime: Double? = nil) {
        self.text = text
        self.mean = mean
        self.startTime = startTime
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = (try? c.decode(String.self, forKey: .text))
            ?? (try? c.decode(String.self, forKey: .content))
            ?? (try? c.decode(String.self, forKey: .sentence))
            ?? ""
        mean = (try? c.decode(String.self, forKey: .mean)) ?? (try? c.decode(String.self, forKey: .translate))
        startTime = (try? c.decode(Double.self, forKey: .startTime)) ?? (try? c.decode(Double.self, forKey: .start_time))
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(text, forKey: .text)
        try c.encodeIfPresent(mean, forKey: .mean)
        try c.encodeIfPresent(startTime, forKey: .startTime)
    }
}

struct SongSentences: Codable {
    let Data: [SongSentenceItem]?
}

struct PodcastEpisode: Codable, Equatable {
    let title: String
    let summary: String
    let duration: String
    let link: String
}

struct UnifiedExamQuestion: Codable {
    let id: String
    let sectionTitle: String
    let prompt: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
}

struct UnifiedExamPackage: Codable {
    let id: String
    let track: TodaiiTrack
    let title: String
    let levelBadge: String
    let durationMinutes: Int
    let questions: [UnifiedExamQuestion]
}

struct MyReadingItem: Codable, Equatable {
    let id: String
    let track: TodaiiTrack
    let title: String
    let bodyText: String
    let createdAt: Date
}

struct SavedWordRecord: Equatable {
    let word: String
    let phonetic: String
    let mean: String
    let note: String
    let category: String
    let level: String
    let track: TodaiiTrack
    let date: Date
}

struct APIAuthResult: Codable {
    let status: Int?
    let token: String?
    let message: String?
    let name: String?
    let email: String?
}

// Resilient parser for live CouchDB-envelope & nested-content JSON across all 4 Todaii APIs
enum TodaiiAPIParser {
    private static let posixUTCFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()

    static func parseNewsList(data: Data, track: TodaiiTrack, fallbackDifficult: Bool) -> [News] {
        guard let json = try? JSONSerialization.jsonObject(with: data) else { return [] }
        let rawItems: [[String: Any]]
        if let arr = json as? [[String: Any]] {
            rawItems = arr
        } else if let dict = json as? [String: Any] {
            rawItems = (dict["results"] as? [[String: Any]])
                ?? (dict["data"] as? [[String: Any]])
                ?? []
        } else {
            return []
        }

        var parsed: [News] = []
        var seenIds = Set<String>()
        for item in rawItems {
            let value = (item["value"] as? [String: Any]) ?? item
            let id = extractString(item["id"])
                ?? extractString(item["_id"])
                ?? extractString(item["news_id"])
                ?? extractString(value["id"])
                ?? extractString(value["_id"])
                ?? UUID().uuidString

            guard seenIds.insert(id).inserted else { continue }

            let rawTitle = (value["title"] as? String) ?? (item["title"] as? String) ?? ""
            let cleanTitle = rawTitle.todaiiPlainText
            guard !cleanTitle.isEmpty else { continue }

            let body = (value["body"] as? String)
                ?? (value["textbody"] as? String)
                ?? (item["body"] as? String)
                ?? (item["textbody"] as? String)
            let textmore = (value["textmore"] as? String) ?? (item["textmore"] as? String)

            let rawDesc = (value["desc"] as? String)
                ?? (value["description"] as? String)
                ?? (item["desc"] as? String)
                ?? (item["description"] as? String)
                ?? ""
            let cleanDescDirect = rawDesc.todaiiPlainText
            let cleanDesc: String
            if !cleanDescDirect.isEmpty {
                cleanDesc = cleanDescDirect
            } else if let body = body {
                let bodyPlain = body.todaiiPlainText
                cleanDesc = bodyPlain.count > 160 ? String(bodyPlain.prefix(160)) + "..." : bodyPlain
            } else {
                cleanDesc = ""
            }

            let cursorKey = extractCursorKey(item["key"]) ?? extractString(value["date"]) ?? extractString(value["pubDate"])
            let pubDate = extractString(value["date"])
                ?? extractString(value["pubDate"])
                ?? extractString(item["date"])
                ?? extractString(item["time"])
                ?? cursorKey

            let rawType = (value["type"] as? String ?? item["type"] as? String ?? "").lowercased()
            var isDiff = rawType == "normal" || rawType.contains("difficult") || rawType.contains("hard") || fallbackDifficult

            let levelLabel = extractLevelLabel(value: value, track: track, isDifficult: &isDiff)
            let topic = extractString(value["topic"])
                ?? extractString(value["kind"])
                ?? (value["fields"] as? [String: Any])?.keys.sorted().first

            let sourceName = extractString(value["nameLink"]) ?? extractString(value["source"]) ?? "TODAII"
            let audio = extractAudioPath(value["audio"]) ?? extractAudioPath(item["audio"])
            let image = extractString(value["image"]) ?? extractString(item["image"])
            let video = extractString(value["video"]) ?? extractString(item["video"])
            let link = extractString(value["link"]) ?? extractString(item["link"])

            parsed.append(News(
                id: id,
                title: cleanTitle,
                desc: cleanDesc,
                image: image,
                audio: audio,
                video: video,
                pubDate: pubDate,
                sourceName: sourceName,
                level: levelLabel,
                topic: topic,
                isDifficult: isDiff,
                rawTitleHTML: rawTitle,
                bodyHTML: body,
                textmoreHTML: textmore,
                link: link,
                cursorKey: cursorKey
            ))
        }
        return parsed
    }

    static func parseNewsDetail(data: Data, track: TodaiiTrack, fallbackNews: News? = nil) -> ResultDetail? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let root = (json["result"] as? [String: Any])
            ?? (json["data"] as? [String: Any])
            ?? json
        let content = root["content"] as? [String: Any]

        let rawTitle = (root["title"] as? String)
            ?? fallbackNews?.rawTitleHTML
            ?? fallbackNews?.title
            ?? ""
        let textbody = (content?["textbody"] as? String)
            ?? (content?["body"] as? String)
            ?? (root["textbody"] as? String)
            ?? (root["body"] as? String)
            ?? fallbackNews?.bodyHTML
            ?? ""
        guard !textbody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }

        let textmore = (content?["textmore"] as? String)
            ?? (root["textmore"] as? String)
            ?? fallbackNews?.textmoreHTML
            ?? ""
        let rawDesc = (root["desc"] as? String)
            ?? (root["description"] as? String)
            ?? ""
        let cleanDesc = rawDesc.todaiiPlainText.isEmpty ? (fallbackNews?.desc ?? "") : rawDesc.todaiiPlainText

        let id = extractString(root["_id"])
            ?? extractString(root["id"])
            ?? fallbackNews?.id
            ?? ""
        let audio = extractAudioPath(content?["audio"])
            ?? extractAudioPath(root["audio"])
            ?? fallbackNews?.audio
        let image = extractString(content?["image"])
            ?? extractString(root["image"])
            ?? fallbackNews?.image
        let video = extractString(content?["video"])
            ?? extractString(root["video"])
            ?? fallbackNews?.video
        let sourceName = extractString(root["nameLink"])
            ?? extractString(root["source"])
            ?? fallbackNews?.sourceName
        let pubDate = extractString(root["pubDate"])
            ?? extractString(root["date"])
            ?? fallbackNews?.pubDate
        let link = extractString(root["link"]) ?? fallbackNews?.link

        var dummyDiff = fallbackNews?.isDifficult ?? false
        let level = extractLevelLabel(value: root, track: track, isDifficult: &dummyDiff) ?? fallbackNews?.level

        return ResultDetail(
            id: id,
            title: rawTitle,
            desc: cleanDesc,
            textbody: textbody,
            textmore: textmore,
            audio: audio,
            video: video,
            image: image,
            sourceName: sourceName,
            pubDate: pubDate,
            link: link,
            level: level,
            levelBreakdown: [:]
        )
    }

    static func extractAudioPath(_ any: Any?) -> String? {
        if let str = any as? String {
            let t = str.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        if let dict = any as? [String: Any] {
            if let preferred = dict["204"] as? String, !preferred.isEmpty {
                return preferred
            }
            for key in dict.keys.sorted() {
                if let val = dict[key] as? String, !val.isEmpty {
                    return val
                }
            }
        }
        return nil
    }

    private static func extractString(_ any: Any?) -> String? {
        if let s = any as? String {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        if let i = any as? Int { return "\(i)" }
        if let i = any as? Int64 { return "\(i)" }
        return nil
    }

    private static func extractCursorKey(_ any: Any?) -> String? {
        if let s = any as? String, !s.isEmpty {
            return s
        }
        if let n = any as? NSNumber {
            let ms = n.doubleValue
            if ms > 1_000_000_000_000 {
                return posixUTCFormatter.string(from: Date(timeIntervalSince1970: ms / 1000.0))
            } else if ms > 1_000_000_000 {
                return posixUTCFormatter.string(from: Date(timeIntervalSince1970: ms))
            }
        }
        return nil
    }

    private static func extractLevelLabel(value: [String: Any], track: TodaiiTrack, isDifficult: inout Bool) -> String? {
        switch track {
        case .japanese:
            if let n = value["level"] as? Int, (1...5).contains(n) {
                if n <= 2 { isDifficult = true }
                return "N\(n)"
            }
            if let s = value["level"] as? String, !s.isEmpty {
                if let n = Int(s), (1...5).contains(n) {
                    if n <= 2 { isDifficult = true }
                    return "N\(n)"
                }
                return s
            }
            return isDifficult ? "N1–N2" : "N4–N5"
        case .chinese:
            if let s = value["level"] as? String, !s.isEmpty { return s }
            if let hsk = value["hsk"] as? [String: Any] ?? value["level_hsk"] as? [String: Any] {
                let numeric = hsk.keys.compactMap { Int($0) }.sorted(by: >)
                if let top = numeric.first { return "HSK \(top)" }
            }
            return isDifficult ? "HSK 4–6" : "HSK 1–3"
        case .korean:
            if let s = value["level"] as? String, !s.isEmpty { return s }
            if let topik = value["topik"] as? [String: Any] ?? value["level_topik"] as? [String: Any] {
                if let arr2 = topik["2"] as? [Any], !arr2.isEmpty, (topik["1"] as? [Any])?.count ?? 0 < arr2.count {
                    return "TOPIK II"
                }
                if let arr1 = topik["1"] as? [Any], !arr1.isEmpty {
                    return "TOPIK I"
                }
            }
            return isDifficult ? "TOPIK II" : "TOPIK I"
        case .english:
            if let s = value["level"] as? String, !s.isEmpty { return s }
            return isDifficult ? "C1–C2" : "B1–B2"
        }
    }
}
