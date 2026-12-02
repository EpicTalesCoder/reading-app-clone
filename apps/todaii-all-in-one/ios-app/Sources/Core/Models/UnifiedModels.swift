import Foundation

// Port of News, ResultDetail, DictWord, JLPTData, Song, Podcast models across all 4 IPAs
// Evidence: CoreData 23.mom (Japanese), 14.mom (Chinese/Korean), 15.mom (English)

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

    enum CodingKeys: String, CodingKey {
        case id, _id, news_id, title, desc, description, image, audio, video, pubDate, date, source, nameLink, level, topic, type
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
        isDifficult: Bool = false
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
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let s = try? c.decode(String.self, forKey: .id) { id = s }
        else if let i = try? c.decode(Int.self, forKey: .id) { id = "\(i)" }
        else if let s = try? c.decode(String.self, forKey: ._id) { id = s }
        else if let s = try? c.decode(String.self, forKey: .news_id) { id = s }
        else { id = UUID().uuidString }

        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        desc = (try? c.decode(String.self, forKey: .desc)) ?? (try? c.decode(String.self, forKey: .description)) ?? ""
        image = try? c.decode(String.self, forKey: .image)
        audio = try? c.decode(String.self, forKey: .audio)
        video = try? c.decode(String.self, forKey: .video)
        pubDate = (try? c.decode(String.self, forKey: .pubDate)) ?? (try? c.decode(String.self, forKey: .date))
        sourceName = (try? c.decode(String.self, forKey: .nameLink)) ?? (try? c.decode(String.self, forKey: .source))
        level = try? c.decode(String.self, forKey: .level)
        topic = try? c.decode(String.self, forKey: .topic)
        let rawType = (try? c.decode(String.self, forKey: .type)) ?? ""
        isDifficult = rawType.lowercased().contains("difficult") || rawType.lowercased().contains("hard")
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
