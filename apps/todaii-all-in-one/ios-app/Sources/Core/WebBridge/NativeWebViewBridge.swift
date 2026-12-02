import Foundation
import WebKit

// Port of WKWebViewJavascriptBridge + multi-track HTML template injector
// Evidence: WebTemplates/{japanese,chinese,korean,english}/{news,sentence,translate,hanzi-writer,analysis_word,lesson_info,new_jlpt}.html
final class NativeWebViewBridge: NSObject, WKScriptMessageHandler {
    private weak var webView: WKWebView?
    var onLookupText: ((String) -> Void)?
    var onHighlightRequested: ((String) -> Void)?

    func attach(to webView: WKWebView) {
        self.webView = webView
        let ucc = webView.configuration.userContentController
        ucc.removeScriptMessageHandler(forName: "todaiiBridge")
        ucc.add(self, name: "todaiiBridge")

        let shim = """
        window.WKWebViewJavascriptBridge = {
            callHandler: function(name, data, cb) {
                if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.todaiiBridge) {
                    window.webkit.messageHandlers.todaiiBridge.postMessage({handler: name, data: data || {}});
                }
                if (cb) { try { cb({}); } catch(e) {} }
            },
            registerHandler: function(name, fn) {
                window.__todaiiHandlers = window.__todaiiHandlers || {};
                window.__todaiiHandlers[name] = fn;
            }
        };
        """
        let script = WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        ucc.addUserScript(script)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        let handler = (body["handler"] as? String) ?? ""
        let data = (body["data"] as? [String: Any]) ?? [:]
        if handler == "onSelectionChange" || handler == "registerRubyEvent" {
            let word = (data["word"] as? String)
                ?? (data["text"] as? String)
                ?? (data["selectedText"] as? String)
                ?? ""
            let clean = word.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                onLookupText?(clean)
            }
        } else if handler == "highlightMarks" {
            if let id = data["id"] as? String {
                onHighlightRequested?(id)
            }
        }
    }

    func callJS(_ script: String) {
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }

    func templateURL(name: String, track: TodaiiTrack) -> URL? {
        Bundle.main.url(forResource: name, withExtension: "html", subdirectory: "WebTemplates/\(track.webTemplateSubdir)")
            ?? Bundle.main.url(forResource: name, withExtension: "html", subdirectory: "WebTemplates/japanese")
    }

    func renderHTML(templateName: String, track: TodaiiTrack, bodyHTML: String, extraTokens: [String: String] = [:]) -> String {
        guard let url = templateURL(name: templateName, track: track),
              var html = try? String(contentsOf: url, encoding: .utf8) else {
            return wrapFallbackHTML(bodyHTML: bodyHTML, track: track)
        }

        let themes = MyThemes.shared
        let prefs = MyUserDefault.shared
        let fontFamily: String
        switch track {
        case .japanese: fontFamily = "WixMadeforText-Regular"
        case .english: fontFamily = "SVN-Poppins-Regular"
        default: fontFamily = "-apple-system, Helvetica Neue, sans-serif"
        }

        var replacements: [String: String] = [
            "<bodyColor>": themes.bodyHex,
            "<rubyColor>": themes.rubyHex,
            "<linkColor>": themes.linkHex,
            "<fontFamily>": fontFamily,
            "<latinRegular>": "WixMadeforText-Regular",
            "<latinMedium>": "WixMadeforText-Medium",
            "<latinSemiBold>": "WixMadeforText-SemiBold",
            "<myFontSize>": "\(Int(prefs.fontSize))",
            "<fontSize>": "\(Int(prefs.fontSize))",
            "<titleFontSize>": "\(Int(prefs.titleFontSize))",
            "<furiganaSize>": "\(Int(prefs.furiganaSize))",
            "<initFuriganaLevel>": prefs.showFurigana ? "5" : "0",
            "<lineHeight>": String(format: "%.2f", prefs.lineHeight),
            "<myLetterSpacing>": String(format: "%.2f", prefs.letterSpacing),
            "<news_body>": bodyHTML,
            "<jlpt_body>": bodyHTML,
            "<mainColor>": themes.rubyHex,
            "<subColor>": themes.isDark ? "#9CA3AF" : "#4B5563",
            "<answerColor>": themes.linkHex,
            "<mainFontSize>": "\(Int(prefs.fontSize))",
            "<subFontSize>": "\(Int(max(12, prefs.fontSize - 2)))",
            "<answerFontSize>": "\(Int(prefs.fontSize))",
            "<answerFontFamily>": fontFamily,
            "<subFontFamily>": fontFamily,
            "<title_info>": extraTokens["<title_info>"] ?? "",
            "<desc_info>": extraTokens["<desc_info>"] ?? bodyHTML
        ]
        for (k, v) in extraTokens {
            replacements[k] = v
        }
        for (k, v) in replacements {
            html = html.replacingOccurrences(of: k, with: v)
        }
        return html
    }

    private func wrapFallbackHTML(bodyHTML: String, track: TodaiiTrack) -> String {
        let themes = MyThemes.shared
        let prefs = MyUserDefault.shared
        return """
        <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1.0">
        <style>
        body { background: \(themes.bodyHex); color: \(themes.rubyHex); font-size: \(Int(prefs.fontSize))px; line-height: \(prefs.lineHeight); padding: 14px; font-family: -apple-system, sans-serif; }
        a { color: \(themes.linkHex); }
        rt { font-size: 0.6em; opacity: 0.85; }
        </style></head><body>\(bodyHTML)</body></html>
        """
    }
}
