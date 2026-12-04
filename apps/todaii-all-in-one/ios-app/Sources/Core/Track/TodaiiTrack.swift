import UIKit

// Evidence: 4 decrypted Todaii reading apps (EasyJapaneseNews 4.5.6, EasyChineseNews 1.6.8, EasyKoreanNews 2.2.6, EasyEnglishNews 1.9.0)
extension Notification.Name {
    static let todaiiTrackDidChange = Notification.Name("TodaiiAllInOne.trackDidChange")
    static let todaiiThemeDidChange = Notification.Name("TodaiiAllInOne.themeDidChange")
    static let todaiiSettingsDidChange = Notification.Name("TodaiiAllInOne.settingsDidChange")
    static let todaiiSavedStateDidChange = Notification.Name("TodaiiAllInOne.savedStateDidChange")
}

struct RSSChannelSpec: Equatable {
    let title: String
    let feedURL: String
    let subtitle: String
}

enum TodaiiTrack: String, CaseIterable, Codable {
    case japanese
    case chinese
    case korean
    case english

    var displayName: String {
        switch self {
        case .japanese: return "Japanese"
        case .chinese: return "Chinese"
        case .korean: return "Korean"
        case .english: return "English"
        }
    }

    var nativeSubtitle: String {
        switch self {
        case .japanese: return "日本語 · JLPT N5–N1"
        case .chinese: return "中文 · HSK 1–6"
        case .korean: return "한국어 · TOPIK I–II"
        case .english: return "English · IELTS / TOEIC"
        }
    }

    var shortBadge: String {
        switch self {
        case .japanese: return "JP"
        case .chinese: return "CN"
        case .korean: return "KR"
        case .english: return "EN"
        }
    }

    var flagEmoji: String {
        switch self {
        case .japanese: return "🇯🇵"
        case .chinese: return "🇨🇳"
        case .korean: return "🇰🇷"
        case .english: return "🇬🇧"
        }
    }

    var colorAssetName: String {
        switch self {
        case .japanese: return "TrackJapanese"
        case .chinese: return "TrackChinese"
        case .korean: return "TrackKorean"
        case .english: return "TrackEnglish"
        }
    }

    var fallbackTintHex: String {
        switch self {
        case .japanese: return "#E53935"
        case .chinese: return "#D9381E"
        case .korean: return "#2563EB"
        case .english: return "#0EA5E9"
        }
    }

    var tintColor: UIColor {
        UIColor(named: colorAssetName) ?? UIColor.todaiiHex(fallbackTintHex)
    }

    // Evidence: api-endpoints.txt & live Todaii v2 endpoints verified 2026-12-04
    var newsBaseURL: String {
        switch self {
        case .japanese: return "https://api2.easyjapanese.net/api/"
        case .chinese: return "https://api.easychinese.io/api/"
        case .korean: return "https://api.todaikorean.com/api/"
        case .english: return "https://api.todaienglish.com/api/"
        }
    }

    var audioBaseURL: String {
        switch self {
        case .japanese: return "https://vod-stream.nhk.jp/news/easy_audio/"
        case .chinese: return "https://admin.todaienglish.com/"
        case .korean: return "https://audio.todaikorean.com/audios/"
        case .english: return "https://admin.todaienglish.com/"
        }
    }

    var pikasmartLanguageCode: String {
        switch self {
        case .japanese: return "ja"
        case .chinese: return "cn"
        case .korean: return "ko"
        case .english: return "en"
        }
    }

    var googleTranslateSourceCode: String {
        switch self {
        case .japanese: return "ja"
        case .chinese: return "zh-CN"
        case .korean: return "ko"
        case .english: return "en"
        }
    }

    var defaultSpeechLocale: String {
        switch self {
        case .japanese: return "ja-JP"
        case .chinese: return "zh-CN"
        case .korean: return "ko-KR"
        case .english: return MyUserDefault.shared.englishVoiceAccent == "uk" ? "en-GB" : "en-US"
        }
    }

    var visionOCRLanguages: [String] {
        switch self {
        case .japanese: return ["ja-JP", "en-US"]
        case .chinese: return ["zh-Hans", "zh-Hant", "en-US"]
        case .korean: return ["ko-KR", "en-US"]
        case .english: return ["en-US", "en-GB"]
        }
    }

    var handwritingITC: String? {
        switch self {
        case .japanese: return "ja-t-i0-handwrit"
        case .chinese: return "zh-t-i0-handwrit"
        case .korean: return "ko-t-i0-handwrit"
        case .english: return nil
        }
    }

    var handwritingLanguageCode: String? {
        switch self {
        case .japanese: return "ja"
        case .chinese: return "zh_CN"
        case .korean: return "ko"
        case .english: return nil
        }
    }

    var supportsFuriganaOrPinyin: Bool {
        self == .japanese || self == .chinese
    }

    var phoneticToggleTitle: String {
        switch self {
        case .japanese: return "Furigana"
        case .chinese: return "Pinyin"
        case .korean: return "Romaja"
        case .english: return "IPA"
        }
    }

    var examSectionTitle: String {
        switch self {
        case .japanese: return "JLPT & Lessons"
        case .chinese: return "HSK 1–6"
        case .korean: return "TOPIK I–II"
        case .english: return "IELTS / TOEIC / TOEFL"
        }
    }

    var examLevels: [(id: String, title: String, subtitle: String)] {
        switch self {
        case .japanese:
            return [
                ("5", "JLPT N5", "Beginner · Basic Kanji & Grammar"),
                ("4", "JLPT N4", "Elementary · Daily Reading & Listening"),
                ("3", "JLPT N3", "Intermediate · Newspaper Bridge"),
                ("2", "JLPT N2", "Upper-Int · Business & NHK Standard"),
                ("1", "JLPT N1", "Advanced · Academic & Editorial")
            ]
        case .chinese:
            return [
                ("1", "HSK 1", "150 essential words · Pinyin support"),
                ("2", "HSK 2", "300 words · Daily conversations"),
                ("3", "HSK 3", "600 words · Short paragraphs"),
                ("4", "HSK 4", "1,200 words · News summaries"),
                ("5", "HSK 5", "2,500 words · Long-form reading"),
                ("6", "HSK 6", "5,000+ words · Native articles")
            ]
        case .korean:
            return [
                ("1", "TOPIK I (Lv 1–2)", "Listening & Reading · Daily Korean"),
                ("2", "TOPIK II (Lv 3–6)", "Listening, Grammar & Essay Reading")
            ]
        case .english:
            return [
                ("ielts", "IELTS Reading", "Academic passages & True/False/NG"),
                ("toeic", "TOEIC L&R", "Part 5 Grammar & Part 7 Passages"),
                ("toefl", "TOEFL iBT", "University science & humanities")
            ]
        }
    }

    // Evidence: Hardcoded RSS podcast feeds extracted from EasyChineseNews / EasyKoreanNews / EasyEnglishNews / EasyJapaneseNews binaries
    var podcastChannels: [RSSChannelSpec] {
        switch self {
        case .japanese:
            return [
                RSSChannelSpec(title: "NHK Radio News (Easy)", feedURL: "https://www.nhk.or.jp/r-news/podcast/nhkradionews.xml", subtitle: "Official Japanese broadcast news"),
                RSSChannelSpec(title: "Bilingual News", feedURL: "https://feeds.libsyn.com/45478/rss", subtitle: "Japanese & English discussion"),
                RSSChannelSpec(title: "Nihongo con Teppei", feedURL: "https://nihongoconteppei.com/feed/podcast/", subtitle: "Natural beginner–intermediate Japanese")
            ]
        case .chinese:
            return [
                RSSChannelSpec(title: "TeaTime Chinese", feedURL: "https://cerys.co/feed/podcast/", subtitle: "Mandarin listening for learners"),
                RSSChannelSpec(title: "Chillchat Mandarin", feedURL: "https://feeds.soundcloud.com/users/soundcloud:users:536324199/sounds.rss", subtitle: "Everyday Chinese dialogues"),
                RSSChannelSpec(title: "I Love Learning Chinese", feedURL: "https://feeds.soundcloud.com/users/soundcloud:users:239302627/sounds.rss", subtitle: "HSK stories & grammar")
            ]
        case .korean:
            return [
                RSSChannelSpec(title: "Real Life Korean", feedURL: "https://reallifekorean.libsyn.com/rss", subtitle: "Conversational Seoul Korean"),
                RSSChannelSpec(title: "TTMIK — Iyagi", feedURL: "https://feeds.soundcloud.com/users/soundcloud:users:29789624/sounds.rss", subtitle: "Intermediate natural Korean stories"),
                RSSChannelSpec(title: "TTMIK — Grammar", feedURL: "https://feeds.soundcloud.com/users/soundcloud:users:28086578/sounds.rss", subtitle: "Core Korean sentence patterns"),
                RSSChannelSpec(title: "Didi's Korean Podcast", feedURL: "https://feeds.buzzsprout.com/815050.rss", subtitle: "Clear TOPIK II listening")
            ]
        case .english:
            return [
                RSSChannelSpec(title: "BBC 6 Minute English", feedURL: "https://podcasts.files.bbci.co.uk/p02pc9tn.rss", subtitle: "Weekly topical discussion + vocab"),
                RSSChannelSpec(title: "The English We Speak", feedURL: "https://podcasts.files.bbci.co.uk/p02pc9zn.rss", subtitle: "Modern UK idioms & phrases"),
                RSSChannelSpec(title: "All Ears English", feedURL: "https://feeds.megaphone.fm/allearsenglish", subtitle: "Natural American fluency"),
                RSSChannelSpec(title: "TED Talks Audio", feedURL: "https://feeds.feedburner.com/TEDTalks_audio", subtitle: "Academic & IELTS listening")
            ]
        }
    }

    var webTemplateSubdir: String { rawValue }
}

final class TodaiiTrackManager {
    static let shared = TodaiiTrackManager()

    private let trackKey = "todaii_allinone_active_track"

    var currentTrack: TodaiiTrack {
        get {
            if let raw = UserDefaults.standard.string(forKey: trackKey),
               let track = TodaiiTrack(rawValue: raw) {
                return track
            }
            return .japanese
        }
        set {
            guard newValue != currentTrack else { return }
            UserDefaults.standard.set(newValue.rawValue, forKey: trackKey)
            NotificationCenter.default.post(name: .todaiiTrackDidChange, object: newValue)
        }
    }

    private init() {}
}
