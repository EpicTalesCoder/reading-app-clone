# App Inventory — `todaii-all-in-one` (4-in-1 EUP / Todaii Reading & Learning Suite)

> **Target Hardware & OS**: iPhone XS Max (`414×896 pt @3x`, A12 Bionic `arm64`, Notch `44 pt` top / `34 pt` bottom, 60 Hz OLED, 4 GB RAM) running **iOS 16.1.1**.
> **FairPlay Decryption Gate**: **PASS — DECRYPTED (`cryptid == 0`)** verified across all 4 source `.ipa` binaries (`LC_ENCRYPTION_INFO_64`).

---

## 1. Source Artifacts Overview (`IPA/reading-app/`)

| # | Track | Source IPA | Original Bundle ID | Version (Build) | Executable & Size | Architecture / `cryptid` / MinOS | Runtime Stack |
|---|---|---|---|---|---|---|---|
| 1 | **Japanese** | `Todaii Japanese-4.5.6.ipa` (106.11 MB) | `mobi.eup.jpnews` | `4.5.6` (`563`) | `EasyJapaneseNews` (41,341,376 B) | `arm64` (`0x100000c`) · **`cryptid = 0`** · Mach-O MinOS `15.1.0` (Plist `10.0`) | Native Swift + UIKit (666 `.swift` files, `Alamofire`, `SnapKit`, `RealmSwift`, `RxSwift`, `DGCharts`, `PocketSVG`, `CoreData 23.mom`) |
| 2 | **Chinese** | `Todaii Chinese-1.6.8.ipa` (41.05 MB) | `mobi.eup.cnnews` | `1.6.8` (`93`) | `EasyChineseNews` (20,946,608 B) | `arm64` (`0x100000c`) · **`cryptid = 0`** · Mach-O MinOS `12.0.0` (Plist `10.0`) | Native Swift + UIKit (382 `.swift` files, `Alamofire`, `WKWebViewJavascriptBridge`, `Charts`, `CoreData 14.mom`) |
| 3 | **Korean** | `Todaii Korean-2.2.6.ipa` (24.14 MB) | `mobi.eup.konews` | `2.2.6` (`46`) | `EasyKoreanNews` (20,919,408 B) | `arm64` (`0x100000c`) · **`cryptid = 0`** · Mach-O MinOS `12.0.0` (Plist `10.0`) | Native Swift + UIKit (shared EUP template + TOPIK exam module, `CoreData 14.mom`) |
| 4 | **English** | `Todaii English-1.9.0.ipa` (52.98 MB) | `mobi.eup.easyenglish` | `1.9.0` (`109`) | `EasyEnglishNews` (47,755,136 B) | `arm64` (`0x100000c`) · **`cryptid = 0`** · Mach-O MinOS `12.0.0` (Plist `10.0`) | Native Swift + UIKit (66 VCs, `OnboardingVC`, `GameChooseVC`, `GameSpeakingVC`, `CoreData 15.mom`) |

---

## 2. Mach-O & Decryption Evidence (`analysis/metadata/macho-headers.txt`)

- **`EasyJapaneseNews`**: `cputype = 0x100000c` (`arm64`), `ncmds = 114`, **`cryptid = 0`**, `LC_BUILD_VERSION platform = 2 (IOS)`, `minos = 15.1.0`, `sdk = 27.2.0`.
- **`EasyChineseNews`**: `cputype = 0x100000c` (`arm64`), **`cryptid = 0`**, `IOS`, MinOS Plist `10.0`.
- **`EasyKoreanNews`**: `cputype = 0x100000c` (`arm64`), **`cryptid = 0`**, `IOS`, MinOS Plist `10.0`.
- **`EasyEnglishNews`**: `cputype = 0x100000c` (`arm64`), **`cryptid = 0`**, `IOS`, MinOS Plist `10.0`.

---

## 3. Extracted & Bundled Original Resources (`Sources/Resources/`)

- **WebTemplates (`Sources/Resources/WebTemplates/{japanese,chinese,korean,english}/`, folder reference)**:
  - `japanese/`: `news.html`, `sentence.html`, `translate.html`, `analysis_word.html`, `lesson_info.html`, `new_jlpt.html`, `cell_main.html`, `cell_example.html`
  - `chinese/`: `news.html`, `sentence.html`, `translate.html`, `hanzi-writer.html`, `cell_main.html`, `cell_example.html`
  - `korean/`: `news.html`, `sentence.html`, `translate.html`
  - `english/`: `news.html`, `sentence.html`, `translate.html`
- **OfflineData (`Sources/Resources/OfflineData/{japanese,chinese,korean}/`, folder reference)**:
  - `japanese/`: `lv_word.json` (446 KB JLPT N5–N1 word tags), `conjugation.txt` (745 KB verb conjugation rules), `jaen.txt` (5.64 MB JA-EN offline dictionary)
  - `chinese/`: `hsk.txt` (39 KB HSK 1–6 level list), `miniKanji.json` (199 KB Hanzi decomposition), `cnvi.txt` (2.08 MB CN-VI offline dictionary)
  - `korean/`: `kovi.txt` (1.63 MB KO-VI offline dictionary), `topik.txt` (50 KB TOPIK I/II vocabulary)
- **Bundled Fonts (`Sources/Resources/Fonts/`, registered in `Info.plist` `UIAppFonts`)**:
  - From Japanese 4.5.6: `WixMadeforText-Regular.ttf`, `WixMadeforText-Medium.ttf`, `WixMadeforText-SemiBold.ttf`, `WixMadeforText-Bold.ttf`, `MPLUS1-Regular.ttf`, `MPLUS1-Medium.ttf`, `MPLUS1-Bold.ttf`
  - From English 1.9.0: `SVN-Poppins-Regular.ttf`, `SVN-Poppins-Medium.ttf`, `SVN-Poppins-SemiBold.ttf`, `SVN-Poppins-Bold.ttf`, `Merriweather-Regular.ttf`, `Merriweather-Bold.ttf`
- **Audio & Visual Assets**:
  - `Audio/`: `answer_right.wav`, `answer_wrong.mp3` (from Japanese 4.5.6)
  - `Assets.xcassets/`: Decoded non-`CgBI` `AppIcon-1024.png` (opaque RGB `1024×1024` from Japanese 4.5.6), `ic_clock_news`, `ic_clock_news_dark`, `HSK_01..06`, helper imagesets (`empty`, `error`, `hint`, `congratulation`), and semantic light/dark ColorSets.
- **Localizations (`*.lproj/Localizable.strings`)**:
  - Merged 14 locales (`en`, `vi`, `ja`, `zh-Hans`, `zh-Hant`, `ko`, `es`, `fr`, `id`, `pt-BR`, `ru`, `th`, `uk`, `my`) from all 4 apps.

---

## 4. Omitted Third-Party Ad / Telemetry / Paywall SDKs

To keep memory well under iPhone XS Max's 4 GB RAM ceiling, remove tracking, and ensure ad-free offline/online reading without App Store receipt traps, the following third-party frameworks are intentionally omitted:
- Ad Networks: `GoogleMobileAds`, `UserMessagingPlatform`, `AppLovinSDK`, `InMobiSDK`, `UnityAds`, `FBAudienceNetwork`
- Attribution / Social / Analytics: `AdjustSigSdk`, `FBAEMKit`, `FBSDK*`, `GoogleSignIn`, `Firebase*`, `GoogleAppMeasurement*`
- IAP Paywalls: `SwiftyStoreKit` (all reading/exam/analysis/my-reading modes cleanly unlocked)
