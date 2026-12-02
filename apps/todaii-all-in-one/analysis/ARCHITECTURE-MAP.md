# Architecture Map (Stage 1) — `todaii-all-in-one`

> **Evidence Base**: Static binary inspection of `EasyJapaneseNews` (`4.5.6`, `0x1000000+`), `EasyChineseNews` (`1.6.8`), `EasyKoreanNews` (`2.2.6`), and `EasyEnglishNews` (`1.9.0`), plus `analysis/metadata/{Info*.plist.xml, macho-headers.txt, api-endpoints.txt, screens-inventory.txt}`.

---

## 1. Unified 4-in-1 EUP / Todaii White-Label Architecture

All 4 Todaii reading applications share EUP Group's unified 5-tab UIKit + `WKWebView` hybrid engine:
- **Tab 1 — Tin tức / News (`BaseNewsVC`)**: Easy / Difficult difficulty switcher, category/source filters, keyword search, favorite articles, **My Reading** custom passage paste/analyze/TTS reader (from Japanese 4.5.6 `Features/MyReading`, unlocked for all 4 tracks), opening into `DetailNewsVC`.
- **Tab 2 — Video & Podcast (`MediaHubVC`)**: Bilingual YouTube/Pikasmart videos (`pikasmart.com/api/Songs/*` + `/SongSentences/getSentenceLyricVoice` with `language_code = ja | cn | ko | en`) plus curated native RSS Podcasts per track with speed control (`0.75x–1.5x`).
- **Tab 3 — Luyện thi / Exams (`ExamHubVC`)**:
  - **Japanese**: **JLPT N5–N1** mock tests (`jlpt.mazii.net/api/`, `new_jlpt.html`) + JLPT Reading Lessons (`lesson_info.html`, `api/lesson/*`).
  - **Chinese**: **HSK 1–6** exams (`api.easychinese.io/api/gethsk/listhsk` & `/gethsk/hsk`).
  - **Korean**: **TOPIK I & II** exams (`topik-api.migii.net/resapi/Questions/listExam`).
  - **English**: **IELTS / TOEIC / TOEFL** exams (`api.todaienglish.com/api/`).
- **Tab 4 — Từ điển / Dictionary & AI Tools (`DictHubVC`)**: Live & offline multi-mode lookup (`Word`, `Kanji/Hanzi/Hanja`, `Grammar`, `Examples`, plus Japanese `Conjugation` table from `conjugation.txt`), interactive **Hanzi/Kanji Stroke Order** (`hanzi-writer.html`), **Handwriting Draw Canvas** (`inputtools.google.com/request?itc=ja|zh|ko-t-i0-handwrit`), **Apple Vision `VNRecognizeTextRequest`** Camera/Photo OCR (`ja-JP`, `zh-Hans`/`zh-Hant`, `ko-KR`, `en-US`/`en-GB`), and Sentence Translator.
- **Tab 5 — Cá nhân & Sổ tay / Profile & Notebook (`ProfileHubVC`, `NotebookVC`, `VocabGamesVC`)**: Unified 4-track & per-track progress analytics, daily roll-call streak, Vocabulary Notebooks & swipeable **Flashcards** (`FlashcardNewVC`), interactive **Vocabulary Games** (`ChooseGameVC`, `MatchGameVC`, `GameSpeakingVC` with `SFSpeechRecognizer` + `answer_right.wav` / `answer_wrong.mp3`), Day/Night theme, display/TTS settings, and REST login.

**Global Track Switcher (`TrackSwitcherButton` + `TrackHubSheetVC`)**: Mounted directly in the navigation bar of all 5 root tabs so users switch seamlessly between **Japanese (日本語 · JLPT)**, **Chinese (中文 · HSK)**, **Korean (한국어 · TOPIK)**, and **English (EN · IELTS/TOEIC)** without losing reading state, favorites, or notebooks.

---

## 2. Binary Symbol & Screen Parity Mapping

| Feature Module | Japanese (`EasyJapaneseNews 4.5.6`) | Chinese (`EasyChineseNews 1.6.8`) | Korean (`EasyKoreanNews 2.2.6`) | English (`EasyEnglishNews 1.9.0`) | Unified Rebuild Symbol |
|---|---|---|---|---|---|
| **App / Scene / TabBar** | `MyTabBar (0x23cbcb8)`, `Tabbar (0x243f2c0)` | `AppDelegate (0x10116ff90)`, `MyTabBar (0x101172b08)` | `AppDelegate (0x1011593f8)`, `MyTabBar (0x10115c050)` | `AppDelegate (0x10241b86c)`, `MyTabBar (0x10241e2f8)` | `AppDelegate`, `SceneDelegate`, `MyTabBar` |
| **News Feed & Filters** | `NewsVC (0x23c5350)`, `FavouriteNewsVC`, `AnalyseNewsVC`, `Features/MyReading/*` | `BaseNewsVC (0x101166468)`, `ListNewsVC`, `SearchNewsVC` | `BaseNewsVC (0x101150d58)` | `NewsVC`, `TopicSourceVC` | `BaseNewsVC`, `SearchNewsVC`, `FilterNewsPicker`, `MyReadingVC` |
| **Article Reader & Bridge** | `news.html` (`.jlpt-n5..n1`, `registerRubyEvent`, `highlightMarks`), `analysis_word.html` | `DetailNewsVC (0x101180d98)`, `news.html` (HSK 1–6), `sentence.html`, `translate.html` | `DetailNewsVC (0x101169110)`, `news.html` (TOPIK 1–2) | `DetailNewsVC (0x10242a89c)`, `news.html` (TOEIC/IELTS/TOEFL) | `DetailNewsVC`, `NativeWebViewBridge`, `DetailSettingsView`, `TranslateVC`, `ListenRepeatVC`, `AnalysisWordVC`, `WordsReviewVC` |
| **Dictionary & OCR** | `DictNewVC (0x23b4610)`, `HandWriteNewView`, `jaen.txt`, `conjugation.txt`, `lv_word.json` | `DictVC (0x101176290)`, `hanzi-writer.html`, `hsk.txt`, `miniKanji.json`, `cnvi.txt` | `DictVC (0x10115f230)`, `kovi.txt`, `topik.txt` | `DictVC`, `DunnoWord` (`api.dunno.ai`) | `DictHubVC`, `OfflineJapaneseLookup`, `OfflineChineseLookup`, `OfflineKoreanLookup`, `OfflineLookupCoordinator` |
| **Exams & Lessons** | `JLPTNewVC (0x23eb348)`, `JLPTTestVC`, `LessonVC (0x23b8470)`, `new_jlpt.html`, `lesson_info.html` | `HskListVC (0x10117c720)` | `HskListVC (0x101165638)` (`topik-api.migii.net`) | Exam practice (`api.todaienglish.com`) | `ExamHubVC` |
| **Media (Video/Podcast)** | `VideosVC (0x23c7950)`, `AudioNewsOfflineVC` | `VideoVC (0x10116d568)`, `PodcastVC (0x101184310)` | `VideoVC` + 5 RSS Podcasts | `VideoVC` + 4 BBC/TED RSS Podcasts | `MediaHubVC`, `AudioHelper` |
| **Notebooks & Games** | `NotebookVC`, `FlashcardNewVC`, `ChooseGameVC`, `MatchGameVC` | `NotebookVC` + `DictWordsData` | `NotebookVC` | `OnboardingVC`, `GameChooseVC`, `GameMatchVC`, `GameSpeakingVC` | `NotebookVC`, `VocabGamesVC`, `OnboardingVC` |
| **Profile & Theme** | `AccountVC`, `ProfileAnalysticViewModel (0x243b658)`, `MyThemes (0x2446890)` | `ProfileVC (0x101174660)` | `ProfileVC (0x10115da48)` | `ProfileVC`, `MyThemes (0x102420050)`, `MyUserDefault (0x10242e05c)` | `ProfileHubVC`, `MyThemes`, `MyUserDefault` |

---

## 3. Unified CoreData Schema (`CoreDataSchema.swift` — 15 Entities, Track-Isolated)

All persistent records carry `track: String` (`"japanese" | "chinese" | "korean" | "english"`) while faithfully preserving the schema union of Japanese `CoreData 23.mom`, English `CoreData 15.mom`, and Chinese/Korean `CoreData 14.mom`:
`NewsData`, `ValueData`, `ResultDetailData`, `ContentData`, `LevelWordsData`, `DictWordsData`, `CategoryData`, `HistoryData`, `HistoryTestData`, `HistoryVideoData`, `JLPTData`, `JLPTLastData`, `PodcastFeedData`, `CustomReadingData`, `DailyStudyStatData`.

---

## 4. Visual Design System (iPhone XS Max `414×896 pt @3x`)

- **Primary Brand Blue**: `#387EF5` (Day) / `#5D95FF` (Night)
- **Surfaces**: `#F5F7FA` / `#121212` OLED Canvas, `#FFFFFF` / `#1E1E1E` Cards, `#E5E7EB` / `#2E2E32` Hairline Borders
- **Per-Track Level Highlights (from each `news.html`)**:
  - **Japanese JLPT**: `N5 #2F8963`, `N4 #1890FF`, `N3 #7550B9`, `N2 #FADB14`, `N1 #FF4D4F`
  - **Chinese HSK**: `HSK1 #B682FE`, `HSK2 #3B82F6`, `HSK3 #F59E0B`, `HSK4 #10B981`, `HSK5 #EC4899`, `HSK6 #E74C3C`
  - **Korean TOPIK**: `TOPIK I #2ECC71`, `TOPIK II #1973E8`
  - **English Level Bands**: `A1/B1 #10B981`, `B2 #387EF5`, `C1 #7550B9`, `C2 #FF4D4F`
- **Safe Areas**: Pure AutoLayout `view.safeAreaLayoutGuide` — honors XS Max Portrait `44 pt` top / `34 pt` bottom and Landscape `44 pt` side / `21 pt` bottom with zero `UIScreen.main.bounds` or Dynamic Island `59 pt` hardcodes.
