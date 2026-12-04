import Foundation

// Port of EasyEnglishNews.MyUserDefault (0x10242e05c) & EasyJapaneseNews settings store
final class MyUserDefault {
    static let shared = MyUserDefault()

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private enum Keys {
        static let nightMode = "todaii_night_mode"
        static let fontSize = "todaii_font_size"
        static let titleFontSize = "todaii_title_font_size"
        static let furiganaSize = "todaii_furigana_size"
        static let lineHeight = "todaii_line_height"
        static let letterSpacing = "todaii_letter_spacing"
        static let showFurigana = "todaii_show_furigana"
        static let showUnderlines = "todaii_show_underlines"
        static let furiganaLevelMask = "todaii_furigana_level_mask"
        static let userLanguage = "todaii_target_translate_lang"
        static let englishVoiceAccent = "todaii_english_voice_accent"
        static let audioRate = "todaii_audio_rate"
        static let accountEmail = "todaii_account_email"
        static let accountName = "todaii_account_name"
        static let accountToken = "todaii_account_token"
        static let hasSeenOnboarding = "todaii_seen_onboarding"
        static let lastStreakDate = "todaii_last_streak_date"
        static let streakCount = "todaii_streak_count"
    }

    var hasExplicitNightModePreference: Bool {
        defaults.object(forKey: Keys.nightMode) != nil
    }

    func clearExplicitNightModePreference() {
        defaults.removeObject(forKey: Keys.nightMode)
        NotificationCenter.default.post(name: .todaiiThemeDidChange, object: nil)
    }

    var isNightMode: Bool {
        get { defaults.bool(forKey: Keys.nightMode) }
        set {
            defaults.set(newValue, forKey: Keys.nightMode)
            NotificationCenter.default.post(name: .todaiiThemeDidChange, object: nil)
        }
    }

    var fontSize: Double {
        get {
            let v = defaults.double(forKey: Keys.fontSize)
            return v > 0 ? v : 17.0
        }
        set {
            defaults.set(min(28.0, max(13.0, newValue)), forKey: Keys.fontSize)
            NotificationCenter.default.post(name: .todaiiSettingsDidChange, object: nil)
        }
    }

    var titleFontSize: Double {
        get { fontSize + 4.0 }
    }

    var furiganaSize: Double {
        get { max(10.0, fontSize * 0.58) }
    }

    var lineHeight: Double {
        get {
            let v = defaults.double(forKey: Keys.lineHeight)
            return v > 0 ? v : 1.75
        }
        set { defaults.set(newValue, forKey: Keys.lineHeight) }
    }

    var letterSpacing: Double {
        get { defaults.object(forKey: Keys.letterSpacing) as? Double ?? 0.3 }
        set { defaults.set(newValue, forKey: Keys.letterSpacing) }
    }

    var showFurigana: Bool {
        get { defaults.object(forKey: Keys.showFurigana) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Keys.showFurigana)
            NotificationCenter.default.post(name: .todaiiSettingsDidChange, object: nil)
        }
    }

    var showUnderlines: Bool {
        get { defaults.object(forKey: Keys.showUnderlines) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Keys.showUnderlines)
            NotificationCenter.default.post(name: .todaiiSettingsDidChange, object: nil)
        }
    }

    var furiganaLevelMask: Int {
        get { defaults.object(forKey: Keys.furiganaLevelMask) as? Int ?? 5 }
        set { defaults.set(newValue, forKey: Keys.furiganaLevelMask) }
    }

    var userLanguage: String {
        get {
            if let saved = defaults.string(forKey: Keys.userLanguage), !saved.isEmpty {
                return saved
            }
            let pref = Locale.preferredLanguages.first?.lowercased() ?? "en"
            if pref.hasPrefix("vi") { return "vi" }
            if pref.hasPrefix("ja") { return "ja" }
            if pref.hasPrefix("zh") { return "zh-CN" }
            if pref.hasPrefix("ko") { return "ko" }
            return "en"
        }
        set { defaults.set(newValue, forKey: Keys.userLanguage) }
    }

    var englishVoiceAccent: String {
        get { defaults.string(forKey: Keys.englishVoiceAccent) ?? "us" }
        set { defaults.set(newValue, forKey: Keys.englishVoiceAccent) }
    }

    var audioRate: Float {
        get {
            let v = defaults.float(forKey: Keys.audioRate)
            return v > 0 ? v : 1.0
        }
        set { defaults.set(min(1.5, max(0.7, newValue)), forKey: Keys.audioRate) }
    }

    var accountEmail: String? {
        get { defaults.string(forKey: Keys.accountEmail) }
        set { defaults.set(newValue, forKey: Keys.accountEmail) }
    }

    var accountName: String? {
        get { defaults.string(forKey: Keys.accountName) }
        set { defaults.set(newValue, forKey: Keys.accountName) }
    }

    var accountToken: String? {
        get { defaults.string(forKey: Keys.accountToken) }
        set { defaults.set(newValue, forKey: Keys.accountToken) }
    }

    var hasSeenOnboarding: Bool {
        get { defaults.bool(forKey: Keys.hasSeenOnboarding) }
        set { defaults.set(newValue, forKey: Keys.hasSeenOnboarding) }
    }

    var streakCount: Int {
        get { defaults.integer(forKey: Keys.streakCount) }
        set { defaults.set(newValue, forKey: Keys.streakCount) }
    }

    var lastStreakDateString: String? {
        get { defaults.string(forKey: Keys.lastStreakDate) }
        set { defaults.set(newValue, forKey: Keys.lastStreakDate) }
    }
}
