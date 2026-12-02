import XCTest
@testable import TodaiiAllInOne

final class TodaiiAllInOneTests: XCTestCase {
    func testAllFourTracksConfigured() {
        XCTAssertEqual(TodaiiTrack.allCases.count, 4)
        for track in TodaiiTrack.allCases {
            XCTAssertTrue(track.newsBaseURL.hasPrefix("https://"))
            XCTAssertFalse(track.examLevels.isEmpty)
            XCTAssertFalse(track.podcastChannels.isEmpty)
            XCTAssertFalse(track.visionOCRLanguages.isEmpty)
        }
        XCTAssertEqual(TodaiiTrack.japanese.handwritingITC, "ja-t-i0-handwrit")
        XCTAssertEqual(TodaiiTrack.chinese.handwritingITC, "zh-t-i0-handwrit")
        XCTAssertEqual(TodaiiTrack.korean.handwritingITC, "ko-t-i0-handwrit")
        XCTAssertNil(TodaiiTrack.english.handwritingITC)
    }

    func testCoreDataSchemaAndTrackIsolatedStorage() {
        let model = CoreDataSchema.buildModel()
        XCTAssertEqual(model.entities.count, 15)

        let storage = Storage(inMemory: true)
        let jpWord = UnifiedDictEntry(word: "太陽", phonetic: "たいよう", mean: "Sun", levelBadge: "N3", track: .japanese)
        let cnWord = UnifiedDictEntry(word: "科技", phonetic: "kējì", mean: "Technology", levelBadge: "HSK4", track: .chinese)
        let krWord = UnifiedDictEntry(word: "도서관", phonetic: "doseogwan", mean: "Library", levelBadge: "TOPIK I", track: .korean)
        let enWord = UnifiedDictEntry(word: "resilient", phonetic: "/rɪˈzɪl.jənt/", mean: "Adaptable", levelBadge: "C1", track: .english)

        storage.saveWord(jpWord)
        storage.saveWord(cnWord)
        storage.saveWord(krWord)
        storage.saveWord(enWord)

        XCTAssertEqual(storage.savedWords(for: .japanese).count, 1)
        XCTAssertEqual(storage.savedWords(for: .chinese).count, 1)
        XCTAssertEqual(storage.savedWords(for: .korean).count, 1)
        XCTAssertEqual(storage.savedWords(for: .english).count, 1)
        XCTAssertEqual(storage.savedWords(for: nil).count, 4)

        storage.saveExamResult(examId: "n3_1", title: "JLPT N3", score: 85, passed: true, track: .japanese)
        XCTAssertEqual(storage.recentExamHistory(for: .japanese).count, 1)
        XCTAssertEqual(storage.recentExamHistory(for: .chinese).count, 0)
    }

    func testOfflineDictionariesAndConjugation() {
        let conj = OfflineJapaneseLookup.shared.conjugate(verb: "食べる")
        XCTAssertNotNil(conj)
        XCTAssertTrue(conj?.forms.contains(where: { $0.value == "食べます" }) == true)

        XCTAssertGreaterThan(OfflineJapaneseLookup.shared.jlptWordCount, 100)
        XCTAssertGreaterThan(OfflineChineseLookup.shared.hskWordCount, 100)
        XCTAssertGreaterThan(OfflineKoreanLookup.shared.topikWordCount, 100)

        let enHits = OfflineLookupCoordinator.shared.searchOffline(query: "resilient", track: .english)
        XCTAssertEqual(enHits.first?.word, "resilient")
    }

    func testHTMLTemplatesAndXSMAXMetrics() {
        let bridge = NativeWebViewBridge()
        for track in TodaiiTrack.allCases {
            let html = bridge.renderHTML(templateName: "news", track: track, bodyHTML: "<p>Todaii Sample</p>")
            XCTAssertTrue(html.contains("Todaii Sample"))
            XCTAssertFalse(html.contains("<bodyColor>"))
            XCTAssertFalse(html.contains("<news_body>"))
        }

        XCTAssertEqual(TodaiiMetrics.xsMaxWidth, 414)
        XCTAssertEqual(TodaiiMetrics.xsMaxHeight, 896)
        XCTAssertEqual(TodaiiMetrics.portraitTopSafeArea, 44)
        XCTAssertEqual(TodaiiMetrics.portraitBottomSafeArea, 34)
    }

    func testRSSFeedParser() {
        let xml = """
        <rss><channel><item><title>Episode 1</title><description><b>Intro</b></description><itunes:duration>05:00</itunes:duration><enclosure url="https://example.com/a.mp3" /></item></channel></rss>
        """.data(using: .utf8)!
        let eps = RSSFeedParser().parse(data: xml)
        XCTAssertEqual(eps.count, 1)
        XCTAssertEqual(eps[0].title, "Episode 1")
        XCTAssertEqual(eps[0].link, "https://example.com/a.mp3")
    }
}
