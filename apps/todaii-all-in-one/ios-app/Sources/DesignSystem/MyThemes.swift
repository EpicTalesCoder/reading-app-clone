import UIKit

// Port of EasyJapaneseNews.MyThemes (0x2446890) & EasyEnglishNews.MyThemes (0x102420050)
final class MyThemes {
    static let shared = MyThemes()

    var isDark: Bool {
        MyUserDefault.shared.isNightMode
    }

    var primaryBlue: UIColor {
        UIColor(named: "AccentColor") ?? (isDark ? UIColor.todaiiHex("#5D95FF") : UIColor.todaiiHex("#387EF5"))
    }

    var backgroundColor: UIColor {
        UIColor(named: "TodaiiBg") ?? (isDark ? UIColor.todaiiHex("#121212") : UIColor.todaiiHex("#F5F7FA"))
    }

    var cardBackgroundColor: UIColor {
        UIColor(named: "TodaiiCardBg") ?? (isDark ? UIColor.todaiiHex("#1E1E1E") : UIColor.todaiiHex("#FFFFFF"))
    }

    var textColor: UIColor {
        UIColor(named: "TodaiiText") ?? (isDark ? UIColor.todaiiHex("#F2F3F5") : UIColor.todaiiHex("#1D2129"))
    }

    var subtextColor: UIColor {
        UIColor(named: "TodaiiSubtext") ?? (isDark ? UIColor.todaiiHex("#9CA3AF") : UIColor.todaiiHex("#6B7280"))
    }

    var borderColor: UIColor {
        UIColor(named: "TodaiiBorder") ?? (isDark ? UIColor.todaiiHex("#2E2E32") : UIColor.todaiiHex("#E5E7EB"))
    }

    var bodyHex: String {
        isDark ? "#121212" : "#FFFFFF"
    }

    var rubyHex: String {
        isDark ? "#F2F3F5" : "#1D2129"
    }

    var linkHex: String {
        isDark ? "#5D95FF" : "#387EF5"
    }

    // Bundled fonts from Japanese 4.5.6 & English 1.9.0 Info.plist UIAppFonts
    func uiFont(size: CGFloat, weight: UIFont.Weight = .regular, track: TodaiiTrack? = nil) -> UIFont {
        let active = track ?? TodaiiTrackManager.shared.currentTrack
        let name: String
        switch active {
        case .english:
            switch weight {
            case .bold, .heavy, .black: name = "SVN-Poppins-Bold"
            case .semibold: name = "SVN-Poppins-SemiBold"
            case .medium: name = "SVN-Poppins-Medium"
            default: name = "SVN-Poppins-Regular"
            }
        case .japanese:
            switch weight {
            case .bold, .heavy, .black: name = "WixMadeforText-Bold"
            case .semibold: name = "WixMadeforText-SemiBold"
            case .medium: name = "WixMadeforText-Medium"
            default: name = "WixMadeforText-Regular"
            }
        default:
            name = ""
        }
        if !name.isEmpty, let f = UIFont(name: name, size: size) {
            return f
        }
        return .systemFont(ofSize: size, weight: weight)
    }

    func serifFont(size: CGFloat, bold: Bool = false) -> UIFont {
        let name = bold ? "Merriweather-Bold" : "Merriweather-Regular"
        return UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: bold ? .bold : .regular)
    }

    func applyWindowInterfaceStyle() {
        let style: UIUserInterfaceStyle = isDark ? .dark : .light
        for scene in UIApplication.shared.connectedScenes {
            guard let ws = scene as? UIWindowScene else { continue }
            for w in ws.windows {
                w.overrideUserInterfaceStyle = style
                w.tintColor = TodaiiTrackManager.shared.currentTrack.tintColor
            }
        }
    }
}

extension UIColor {
    static func todaiiHex(_ hex: String, alpha: CGFloat = 1.0) -> UIColor {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6, let rgb = UInt64(cleaned, radix: 16) else {
            return .systemBlue
        }
        let r = CGFloat((rgb & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((rgb & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(rgb & 0x0000FF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: alpha)
    }
}
