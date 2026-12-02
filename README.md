# Todaii All-in-One (iOS 16.1.1 / iPhone XS Max)

Unified 4-in-1 native Swift/UIKit iOS rebuild combining **Todaii Japanese (JLPT N5-N1)**, **Todaii Chinese (HSK 1-6)**, **Todaii Korean (TOPIK I-II)**, and **Todaii English (IELTS / TOEIC / TOEFL)**.

## Target Profile
- **Device**: iPhone XS Max (`414x896 pt @3x`, A12 `arm64`, Notch `44 pt` top / `34 pt` bottom)
- **iOS**: 16.1.1 (`IPHONEOS_DEPLOYMENT_TARGET: 16.0`, `SWIFT_VERSION: 5.0`)
- **Signing**: Unsigned / Ad-Hoc `.ipa` built via GitHub Actions (`macos-15`)

## Features Included Across All 4 Language Tracks
- Top-bar **Track Switcher** (`JP / CN / KR / EN`) across all 5 tabs
- Graded News Feed (`Easy / Difficult / Saved`), Topic Filters, Search, and **My Reading** custom passage analyzer
- Interactive `WKWebView` Reader with Furigana/Pinyin & level underlines, instant word lookup, Bilingual Translation, Listen & Repeat, Word Analysis, and Audio/TTS speed control
- Bilingual **Videos** (`pikasmart.com`) and curated native **RSS Podcasts**
- Practice **Exams** (`JLPT`, `HSK`, `TOPIK`, `IELTS/TOEIC/TOEFL`) with history tracking
- Live + Offline **Dictionary**, Japanese Conjugation table, Hanzi stroke animation, Handwriting Draw Canvas, and **Apple Vision OCR**
- Track-isolated & Unified **Vocabulary Notebooks**, **Flashcards**, and **Vocabulary Games** (Quiz & Speech Recognition)
- Ad-free, tracking-free, paywall-free (`GoogleMobileAds`, `Firebase`, `Adjust`, `FBSDK`, `SwiftyStoreKit` omitted)

## GitHub Actions CI & Direct `.ipa` Install
Every push to `main` runs `.github/workflows/ios-build-ipa.yml`, verifies `tools/verify-ios-parity.py todaii-all-in-one --ci`, runs XCTests on Simulator, compiles an unsigned `arm64` Release build, applies inside-out ad-hoc codesign, and publishes `todaii-all-in-one-ios16.1.1-arm64.ipa` directly to the `latest-todaii-all-in-one` GitHub Release (installable via **TrollStore 2**, **Sideloadly**, **AltStore**, or **SideStore**).
