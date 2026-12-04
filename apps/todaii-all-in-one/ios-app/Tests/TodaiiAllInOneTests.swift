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
        let savedNight = MyUserDefault.shared.hasExplicitNightModePreference
        let prevNight = MyUserDefault.shared.isNightMode
        defer {
            if savedNight {
                MyUserDefault.shared.isNightMode = prevNight
            } else {
                MyUserDefault.shared.clearExplicitNightModePreference()
            }
        }

        let templates = ["news", "sentence", "translate", "analysis_word"]
        for track in TodaiiTrack.allCases {
            for tpl in templates {
                for dark in [false, true] {
                    let html = bridge.renderHTML(templateName: tpl, track: track, bodyHTML: "<p>Todaii Sample</p>", isDark: dark)
                    XCTAssertTrue(html.contains("Todaii Sample"))
                    XCTAssertFalse(html.contains("<bodyColor>"))
                    XCTAssertFalse(html.contains("<rubyColor>"))
                    XCTAssertFalse(html.contains("<linkColor>"))
                    XCTAssertFalse(html.contains("<marks-color>"))
                    XCTAssertFalse(html.contains("<myFontSize>"))
                    XCTAssertFalse(html.contains("<news_body>"))
                    XCTAssertFalse(html.contains("pxpx"))
                    if dark {
                        XCTAssertTrue(html.contains("background-color: #121212"))
                        XCTAssertTrue(html.contains("color: #F2F3F5"))
                    } else {
                        XCTAssertTrue(html.contains("background-color: #FFFFFF"))
                        XCTAssertTrue(html.contains("color: #1D2129"))
                    }
                }
            }
        }

        MyUserDefault.shared.showFurigana = false
        MyUserDefault.shared.showUnderlines = false
        let hiddenHTML = bridge.renderHTML(templateName: "news", track: .japanese, bodyHTML: "<p>Test</p>", isDark: true)
        XCTAssertTrue(hiddenHTML.contains("rt { display: none !important;"))
        XCTAssertTrue(hiddenHTML.contains("text-decoration: none !important;"))
        MyUserDefault.shared.showFurigana = true
        MyUserDefault.shared.showUnderlines = true

        XCTAssertEqual(TodaiiMetrics.xsMaxWidth, 414)
        XCTAssertEqual(TodaiiMetrics.xsMaxHeight, 896)
        XCTAssertEqual(TodaiiMetrics.portraitTopSafeArea, 44)
        XCTAssertEqual(TodaiiMetrics.portraitBottomSafeArea, 34)
    }

    func testTodaiiLiveJSONParsingAndPlainText() {
        XCTAssertEqual("<ruby><rb><span class=\"jlpt-n5\">日本</span></rb><rt>にほん</rt></ruby> &amp; <b>Test</b>".todaiiPlainText, "日本 & Test")

        // Japanese CouchDB envelope + numeric key & level + nested content.textbody
        let jpFeed = """
        {"results":[{"id":"jp1","key":1796320860000,"date":"2026-12-04","value":{"id":"jp1","level":2,"topic":"society_life","title":"<ruby><rb><span class=\\"jlpt-n3\\">東京</span></rb><rt>とうきょう</rt></ruby>ニュース","body":"<p>本文</p>","audio":"https://audios-news.easyjapanese.net/a.mp3","type":"easy","source":"TODAII"}}]}
        """.data(using: .utf8)!
        let jpList = TodaiiAPIParser.parseNewsList(data: jpFeed, track: .japanese, fallbackDifficult: false)
        XCTAssertEqual(jpList.count, 1)
        XCTAssertEqual(jpList[0].id, "jp1")
        XCTAssertEqual(jpList[0].title, "東京ニュース")
        XCTAssertEqual(jpList[0].level, "N2")
        XCTAssertTrue(jpList[0].isDifficult)
        XCTAssertEqual(jpList[0].bodyHTML, "<p>本文</p>")
        XCTAssertTrue(jpList[0].rawTitleHTML?.contains("<ruby>") == true)

        let jpDetail = """
        {"status":200,"result":{"_id":"jp1","title":"<ruby>東京<rt>とうきょう</rt></ruby>","content":{"textbody":"<p>詳細</p>","audio":"https://audios-news.easyjapanese.net/a.mp3"}}}
        """.data(using: .utf8)!
        let jpParsedDetail = TodaiiAPIParser.parseNewsDetail(data: jpDetail, track: .japanese)
        XCTAssertEqual(jpParsedDetail?.textbody, "<p>詳細</p>")

        // Chinese array + audio dict + HSK levels
        let cnFeed = """
        [{"id":"cn1","key":"2026-12-03 01:52","value":{"id":"cn1","kind":"world","date":"2026-12-04 00:00","title":"<span class=\\"level1-1\\"><ruby>你好<rt>nǐhǎo</rt></ruby></span>","body":"<p>正文</p>","audio":{"204":"audios/cn/204/cn1.mp3"},"type":"normal","hsk":{"4":["发展"]}}}]
        """.data(using: .utf8)!
        let cnList = TodaiiAPIParser.parseNewsList(data: cnFeed, track: .chinese, fallbackDifficult: false)
        XCTAssertEqual(cnList.count, 1)
        XCTAssertEqual(cnList[0].title, "你好")
        XCTAssertEqual(cnList[0].audio, "audios/cn/204/cn1.mp3")
        XCTAssertEqual(cnList[0].level, "HSK 4")
        XCTAssertTrue(cnList[0].isDifficult)

        // Korean & English top-level detail with nested content.body
        let krDetail = """
        {"_id":"kr1","title":"<span>한국</span>","content":{"body":"<p>본문</p>","audio":"https://audio.todaikorean.com/audios/a.mp3"}}
        """.data(using: .utf8)!
        XCTAssertEqual(TodaiiAPIParser.parseNewsDetail(data: krDetail, track: .korean)?.textbody, "<p>본문</p>")

        let enDetail = """
        {"title":"<span>Smart</span>","content":{"body":"<p>Article</p>","audio":"audios/english/e1.mp3"}}
        """.data(using: .utf8)!
        let enParsed = TodaiiAPIParser.parseNewsDetail(data: enDetail, track: .english)
        XCTAssertEqual(enParsed?.textbody, "<p>Article</p>")
        XCTAssertEqual(enParsed?.audio, "audios/english/e1.mp3")
    }

    func testAudioURLNormalization() {
        XCTAssertEqual(
            AudioHelper.resolveAudioURL("audios/cn/204/abc.mp3", track: .chinese)?.absoluteString,
            "https://admin.todaienglish.com/audios/cn/204/abc.mp3"
        )
        XCTAssertEqual(
            AudioHelper.resolveAudioURL("audios/english/e1.mp3", track: .english)?.absoluteString,
            "https://admin.todaienglish.com/audios/english/e1.mp3"
        )
        XCTAssertEqual(
            AudioHelper.resolveAudioURL("audios/kor1.mp3", track: .korean)?.absoluteString,
            "https://audio.todaikorean.com/audios/kor1.mp3"
        )
        XCTAssertEqual(
            AudioHelper.resolveAudioURL("https://audios-news.easyjapanese.net/a.mp3", track: .japanese)?.absoluteString,
            "https://audios-news.easyjapanese.net/a.mp3"
        )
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

    func testConcurrentOfflineDictionaryLookupDoesNotCrash() {
        let queries: [(TodaiiTrack, String)] = [
            (.japanese, "食べる"),
            (.japanese, "日本"),
            (.chinese, "爱"),
            (.chinese, "中国"),
            (.korean, "한국"),
            (.korean, "사랑"),
            (.english, "resilient"),
            (.english, "sustainable")
        ]
        DispatchQueue.concurrentPerform(iterations: 16) { idx in
            let item = queries[idx % queries.count]
            let hits = OfflineLookupCoordinator.shared.searchOffline(query: item.1, track: item.0)
            if item.0 == .english {
                XCTAssertFalse(hits.isEmpty)
            }
            if item.0 == .japanese && item.1 == "食べる" {
                XCTAssertNotNil(OfflineJapaneseLookup.shared.conjugate(verb: "食べる"))
            }
        }
    }

    func testDictionaryLookupSanitizesSpecialCharacters() async {
        let weird = "50% #1 [test] \"quote\"\n日本/語?a=b"
        for track in TodaiiTrack.allCases {
            let hits = await TodaiiUnifiedAPIClient.shared.searchDictionary(query: weird, track: track)
            XCTAssertNotNil(hits)
        }
        let emptyHits = await TodaiiUnifiedAPIClient.shared.searchDictionary(query: "   \n  ", track: .japanese)
        XCTAssertTrue(emptyHits.isEmpty)
    }

    func testGoogleTranslateHelpersAndSelectionClearedShim() {
        XCTAssertEqual(TodaiiUnifiedAPIClient.effectiveTargetLanguage(for: .english, requested: "en"), "vi")
        XCTAssertEqual(TodaiiUnifiedAPIClient.effectiveTargetLanguage(for: .japanese, requested: "vi"), "vi")
        XCTAssertEqual(TodaiiUnifiedAPIClient.effectiveTargetLanguage(for: .japanese, requested: "ja"), "en")

        let longText = String(repeating: "日本政府は新しい方針を検討しています。", count: 60)
        let chunks = TodaiiUnifiedAPIClient.chunkTextForTranslation(longText, maxLength: 400)
        XCTAssertGreaterThan(chunks.count, 1)
        for c in chunks {
            XCTAssertLessThanOrEqual(c.count, 400)
        }

        let c5Data = "[\"Xin chào thế giới\"]".data(using: .utf8)!
        XCTAssertEqual(TodaiiUnifiedAPIClient.parseGoogleTranslateResponse(data: c5Data), "Xin chào thế giới")

        let c5Auto = "[[\"Xin chào\",\"en\"]]".data(using: .utf8)!
        XCTAssertEqual(TodaiiUnifiedAPIClient.parseGoogleTranslateResponse(data: c5Auto), "Xin chào")

        let gtxData = "[[[\"Câu một. \",\"Sentence 1.\",null,null,1],[\"Câu hai.\",\"Sentence 2.\",null,null,1]],null,\"en\"]".data(using: .utf8)!
        XCTAssertEqual(TodaiiUnifiedAPIClient.parseGoogleTranslateResponse(data: gtxData), "Câu một. Câu hai.")

        let mmData = "{\"responseData\":{\"translatedText\":\"Kính thông minh\"}}".data(using: .utf8)!
        XCTAssertEqual(TodaiiUnifiedAPIClient.parseGoogleTranslateResponse(data: mmData), "Kính thông minh")
    }
}
