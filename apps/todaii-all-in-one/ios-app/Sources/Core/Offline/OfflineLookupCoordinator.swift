import Foundation

// Unified offline lookup + offline reading/exam fallback coordinator across all 4 tracks
final class OfflineLookupCoordinator {
    static let shared = OfflineLookupCoordinator()

    private init() {}

    func searchOffline(query: String, track: TodaiiTrack) -> [UnifiedDictEntry] {
        switch track {
        case .japanese: return OfflineJapaneseLookup.shared.search(query: query)
        case .chinese: return OfflineChineseLookup.shared.search(query: query)
        case .korean: return OfflineKoreanLookup.shared.search(query: query)
        case .english: return fallbackEnglishSearch(query: query)
        }
    }

    private func fallbackEnglishSearch(query: String) -> [UnifiedDictEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        let seed: [UnifiedDictEntry] = [
            UnifiedDictEntry(word: "resilient", phonetic: "/rɪˈzɪl.jənt/", mean: "Able to recover quickly from difficulties", extraNote: "adjective · IELTS Band 7.5", levelBadge: "C1", examples: ["Local economies proved remarkably resilient."], track: .english),
            UnifiedDictEntry(word: "sustainable", phonetic: "/səˈsteɪ.nə.bəl/", mean: "Able to be maintained at a certain rate or level", extraNote: "adjective · IELTS / TOEIC", levelBadge: "B2", examples: ["Sustainable energy investment reached a record high."], track: .english),
            UnifiedDictEntry(word: "unprecedented", phonetic: "/ʌnˈpres.ɪ.den.tɪd/", mean: "Never done or known before", extraNote: "adjective · News & Academic", levelBadge: "C1", examples: ["The telescope captured unprecedented images."], track: .english),
            UnifiedDictEntry(word: "collaborate", phonetic: "/kəˈlæb.ə.reɪt/", mean: "Work jointly on an activity or project", extraNote: "verb · Business & TOEIC", levelBadge: "B2", examples: ["Universities collaborate across borders on climate research."], track: .english)
        ]
        return seed.filter { $0.word.lowercased().contains(q) || $0.mean.lowercased().contains(q) }
    }

    func fallbackNews(for track: TodaiiTrack, isDifficult: Bool) -> [News] {
        switch track {
        case .japanese:
            return [
                News(
                    id: "jp_offline_1",
                    title: isDifficult ? "次世代太陽電池の実用化に向けた研究が進展" : "日本の春と桜の開花予報",
                    desc: isDifficult
                        ? "日本各地の研究機関が軽量で曲げられる次世代太陽電池の耐久テストを進めています。"
                        : "今年も日本各地で桜の季節が近づき、多くの人がお花見を楽しみにしています。",
                    pubDate: "Offline Edition",
                    sourceName: "NHK Easy",
                    level: isDifficult ? "N2" : "N4",
                    topic: "Society",
                    isDifficult: isDifficult
                ),
                News(
                    id: "jp_offline_2",
                    title: "東京の新しい交通システムと環境に優しい街づくり",
                    desc: "電気バスと自転車シェアの拡大により、都心部の二酸化炭素排出量が減少しています。",
                    pubDate: "Offline Edition",
                    sourceName: "Todaii JA",
                    level: "N3",
                    topic: "Tech",
                    isDifficult: isDifficult
                )
            ]
        case .chinese:
            return [
                News(
                    id: "cn_offline_1",
                    title: isDifficult ? "人工智能助力城市绿色交通升级" : "越来越多年轻人喜欢骑自行车上班",
                    desc: isDifficult
                        ? "多个城市利用智能调度系统优化公共交通效率，缩短通勤时间。"
                        : "绿色出行不仅有益身体健康，还能减少城市空气污染。",
                    pubDate: "Offline Edition",
                    sourceName: "Todaii CN",
                    level: isDifficult ? "HSK 5" : "HSK 3",
                    topic: "Society",
                    isDifficult: isDifficult
                ),
                News(
                    id: "cn_offline_2",
                    title: "数字图书馆让阅读变得更加方便",
                    desc: "读者可以通过手机随时随地借阅电子书和收听有声读物。",
                    pubDate: "Offline Edition",
                    sourceName: "EasyChinese",
                    level: "HSK 4",
                    topic: "Culture",
                    isDifficult: isDifficult
                )
            ]
        case .korean:
            return [
                News(
                    id: "kr_offline_1",
                    title: isDifficult ? "친환경 에너지 기술 개발에 대한 투자 확대" : "서울의 봄맞이 독서 축제 개막",
                    desc: isDifficult
                        ? "정부와 기업이 차세대 배터리와 태양광 효율 향상을 위해 공동 연구를 진행하고 있습니다."
                        : "주말을 맞아 많은 시민들이 야외 도서관에서 책을 읽으며 여유로운 시간을 보냈습니다.",
                    pubDate: "Offline Edition",
                    sourceName: "Todaii KR",
                    level: isDifficult ? "TOPIK II" : "TOPIK I",
                    topic: "Culture",
                    isDifficult: isDifficult
                )
            ]
        case .english:
            return [
                News(
                    id: "en_offline_1",
                    title: isDifficult ? "Global Cities Accelerate Transition to Smart Microgrids" : "Morning Walking Routines Boost Focus and Memory",
                    desc: isDifficult
                        ? "Urban planners are adopting resilient renewable microgrids to keep essential services running during extreme weather."
                        : "A short twenty-minute walk before studying helps the brain retain new vocabulary more effectively.",
                    pubDate: "Offline Edition",
                    sourceName: "Todaii EN",
                    level: isDifficult ? "C1" : "B1",
                    topic: "Science",
                    isDifficult: isDifficult
                )
            ]
        }
    }

    func fallbackNewsDetail(from news: News, track: TodaiiTrack) -> ResultDetail {
        let htmlBody: String
        switch track {
        case .japanese:
            htmlBody = """
            <p><ruby><rb><span class="jlpt-n4">日本</span></rb><rt>にほん</rt></ruby>の<ruby><rb><span class="jlpt-n4">社会</span></rb><rt>しゃかい</rt></ruby>では、<ruby><rb><span class="jlpt-n3">環境</span></rb><rt>かんきょう</rt></ruby>にやさしい<ruby><rb><span class="jlpt-n3">技術</span></rb><rt>ぎじゅつ</rt></ruby>が<ruby><rb><span class="jlpt-n2">注目</span></rb><rt>ちゅうもく</rt></ruby>されています。</p>
            <p>\(news.desc)</p>
            """
        case .chinese:
            htmlBody = """
            <p><ruby><rb><span class="hsk-3">随着</span></rb><rt>suízhe</rt></ruby><ruby><rb><span class="hsk-2">时间</span></rb><rt>shíjiān</rt></ruby>的<ruby><rb><span class="hsk-4">发展</span></rb><rt>fāzhǎn</rt></ruby>，<ruby><rb><span class="hsk-4">科技</span></rb><rt>kējì</rt></ruby>正在<ruby><rb><span class="hsk-3">改变</span></rb><rt>gǎibiàn</rt></ruby>我们的生活。</p>
            <p>\(news.desc)</p>
            """
        case .korean:
            htmlBody = """
            <p><span class="topik-1">최근</span> <span class="topik-2">사회</span>에서는 <span class="topik-2">지속 가능한</span> <span class="topik-1">생활</span> 방식에 대한 관심이 높아지고 있습니다.</p>
            <p>\(news.desc)</p>
            """
        case .english:
            htmlBody = """
            <p>Researchers highlight how <span class="ielts-3">sustainable</span> habits create <span class="toeic-2">resilient</span> communities over time.</p>
            <p>\(news.desc)</p>
            """
        }
        let breakdown = track == .japanese ? OfflineJapaneseLookup.shared.analyzeArticleJLPTDistribution(text: news.title + " " + news.desc) : [:]
        return ResultDetail(
            id: news.id,
            title: news.title,
            desc: news.desc,
            textbody: htmlBody,
            textmore: news.desc,
            audio: news.audio,
            video: news.video,
            image: news.image,
            sourceName: news.sourceName,
            pubDate: news.pubDate,
            link: nil,
            level: news.level,
            levelBreakdown: breakdown
        )
    }

    func fallbackExamPackage(track: TodaiiTrack, levelId: String, title: String) -> UnifiedExamPackage {
        let qs: [UnifiedExamQuestion]
        switch track {
        case .japanese:
            qs = [
                UnifiedExamQuestion(id: "j1", sectionTitle: "文字・語彙", prompt: "きょうの ニュースを よく（　　）ください。", options: ["よんで", "のんで", "あそんで", "すんで"], correctIndex: 0, explanation: "読む (よむ) turns into te-form よんで meaning 'please read'."),
                UnifiedExamQuestion(id: "j2", sectionTitle: "文法", prompt: "雨が 降って（　　）から、出かけましょう。", options: ["いた", "やんで", "しまって", "おいて"], correctIndex: 1, explanation: "止む (やむ = to stop) fits 'after the rain stops'.")
            ]
        case .chinese:
            qs = [
                UnifiedExamQuestion(id: "c1", sectionTitle: "词汇", prompt: "今天的天气真（　　），我们去公园散步吧。", options: ["舒服", "忙碌", "紧张", "复杂"], correctIndex: 0, explanation: "舒服 (shūfu) means comfortable/pleasant weather."),
                UnifiedExamQuestion(id: "c2", sectionTitle: "语法", prompt: "虽然任务很难，（　　）大家还是按时完成了。", options: ["而且", "但是", "所以", "因为"], correctIndex: 1, explanation: "虽然……但是…… expresses concession ('although... yet...').")
            ]
        case .korean:
            qs = [
                UnifiedExamQuestion(id: "k1", sectionTitle: "어휘", prompt: "도서관에서는 조용히 책을（　　）야 합니다.", options: ["읽어", "먹어", "입어", "신어"], correctIndex: 0, explanation: "읽다 (to read) + -어야 하다 means 'must read'."),
                UnifiedExamQuestion(id: "k2", sectionTitle: "문법", prompt: "한국에 온 지 벌써 일 년이（　　）.", options: ["지났습니다", "만났습니다", "보냈습니다", "배웠습니다"], correctIndex: 0, explanation: "시간이 지나다 means 'time has passed'.")
            ]
        case .english:
            qs = [
                UnifiedExamQuestion(id: "e1", sectionTitle: "Reading Comprehension", prompt: "Choose the closest synonym for 'resilient' in academic news:", options: ["adaptable", "fragile", "temporary", "uncertain"], correctIndex: 0, explanation: "'Resilient' refers to adapting and recovering strongly from challenges."),
                UnifiedExamQuestion(id: "e2", sectionTitle: "Grammar (TOEIC Part 5)", prompt: "The quarterly report will be published (　　) Friday afternoon.", options: ["by", "at", "since", "among"], correctIndex: 0, explanation: "'by Friday' expresses a completion deadline.")
            ]
        }
        return UnifiedExamPackage(id: "\(track.rawValue)_\(levelId)", track: track, title: title, levelBadge: levelId.uppercased(), durationMinutes: 15, questions: qs)
    }
}
