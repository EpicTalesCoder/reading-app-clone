import Foundation
import WebKit

// Port of WKWebViewJavascriptBridge + multi-track HTML template injector
// Evidence: WebTemplates/{japanese,chinese,korean,english}/{news,sentence,translate,hanzi-writer,analysis_word,lesson_info,new_jlpt}.html
final class NativeWebViewBridge: NSObject, WKScriptMessageHandler {
    private weak var webView: WKWebView?
    var onLookupText: ((String) -> Void)?
    var onSelectionCleared: (() -> Void)?
    var onHighlightRequested: ((String) -> Void)?

    func attach(to webView: WKWebView) {
        self.webView = webView
        let ucc = webView.configuration.userContentController
        ucc.removeScriptMessageHandler(forName: "todaiiBridge")
        ucc.add(self, name: "todaiiBridge")

        let shim = """
        (function() {
            var selTimer = null;
            function safePayload(raw) {
                if (!raw || typeof raw !== 'object') { return {}; }
                var out = {};
                if (typeof raw.content === 'string') out.content = raw.content;
                if (typeof raw.word === 'string') out.word = raw.word;
                if (typeof raw.text === 'string') out.text = raw.text;
                if (typeof raw.selectedText === 'string') out.selectedText = raw.selectedText;
                if (typeof raw.id === 'string') out.id = raw.id;
                return out;
            }
            function postBridge(name, payload) {
                try {
                    if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.todaiiBridge) {
                        window.webkit.messageHandlers.todaiiBridge.postMessage({handler: name, data: payload});
                    }
                } catch(e) {}
            }
            window.WKWebViewJavascriptBridge = {
                callHandler: function(name, data, cb) {
                    var payload = safePayload(data);
                    if (name === 'onSelectionChange') {
                        clearTimeout(selTimer);
                        var txt = (payload.content || payload.word || payload.text || payload.selectedText || '').trim();
                        if (!txt) {
                            selTimer = setTimeout(function() {
                                postBridge('onSelectionCleared', {});
                            }, 150);
                            if (cb) { try { cb({}); } catch(e) {} }
                            return;
                        }
                        selTimer = setTimeout(function() {
                            postBridge(name, payload);
                        }, 180);
                    } else {
                        postBridge(name, payload);
                    }
                    if (cb) { try { cb({}); } catch(e) {} }
                },
                registerHandler: function(name, fn) {
                    window.__todaiiHandlers = window.__todaiiHandlers || {};
                    window.__todaiiHandlers[name] = fn;
                }
            };
        })();
        """
        let startScript = WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        ucc.addUserScript(startScript)

        let tapLookupScript = WKUserScript(
            source: "if (typeof enableSelectWhenClick !== 'undefined') { enableSelectWhenClick = true; }",
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: false
        )
        ucc.addUserScript(tapLookupScript)
    }

    func detach() {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "todaiiBridge")
        onLookupText = nil
        onSelectionCleared = nil
        onHighlightRequested = nil
        webView = nil
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        let handler = (body["handler"] as? String) ?? ""
        let data = (body["data"] as? [String: Any]) ?? [:]
        if handler == "onSelectionCleared" {
            DispatchQueue.main.async { [weak self] in
                self?.onSelectionCleared?()
            }
        } else if handler == "onSelectionChange" || handler == "registerRubyEvent" {
            let word = (data["content"] as? String)
                ?? (data["word"] as? String)
                ?? (data["text"] as? String)
                ?? (data["selectedText"] as? String)
                ?? ""
            let clean = word.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                DispatchQueue.main.async { [weak self] in
                    self?.onLookupText?(clean)
                }
            }
        } else if handler == "highlightMarks" {
            if let id = data["id"] as? String {
                DispatchQueue.main.async { [weak self] in
                    self?.onHighlightRequested?(id)
                }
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

    func renderHTML(
        templateName: String,
        track: TodaiiTrack,
        bodyHTML: String,
        extraTokens: [String: String] = [:],
        isDark: Bool? = nil
    ) -> String {
        let dark = isDark ?? MyThemes.shared.isDark
        guard let url = templateURL(name: templateName, track: track),
              var html = try? String(contentsOf: url, encoding: .utf8) else {
            return wrapFallbackHTML(bodyHTML: bodyHTML, track: track, isDark: dark)
        }

        let themes = MyThemes.shared
        let prefs = MyUserDefault.shared
        let fontFamily: String
        switch track {
        case .japanese: fontFamily = "WixMadeforText-Regular, -apple-system, sans-serif"
        case .english: fontFamily = "SVN-Poppins-Regular, -apple-system, sans-serif"
        default: fontFamily = "-apple-system, Helvetica Neue, sans-serif"
        }

        let bgHex = themes.webBackgroundHex(isDark: dark)
        let cardHex = themes.webCardBackgroundHex(isDark: dark)
        let textHex = themes.webTextHex(isDark: dark)
        let subHex = themes.webSubtextHex(isDark: dark)
        let borderHex = themes.webBorderHex(isDark: dark)
        let rubyHex = themes.rubyHex(isDark: dark)
        let linkHex = themes.linkHex(isDark: dark)
        let marksHex = themes.marksHex(isDark: dark)

        let bodySizePx = "\(Int(prefs.fontSize))px"
        let titleSizePx = "\(Int(prefs.titleFontSize))px"
        let subSizePx = "\(Int(max(12, prefs.fontSize - 2)))px"
        let furiganaSizePx = "\(Int(prefs.furiganaSize))px"

        // Replace `<token>px` first so templates with `px` (translate.html) and without `px` (news.html) both render valid CSS.
        let unitTokens: [(String, String)] = [
            ("<myFontSize>px", bodySizePx),
            ("<fontSize>px", bodySizePx),
            ("<titleFontSize>px", titleSizePx),
            ("<mainFontSize>px", bodySizePx),
            ("<subFontSize>px", subSizePx),
            ("<answerFontSize>px", bodySizePx),
            ("<furiganaSize>px", furiganaSizePx)
        ]
        for (k, v) in unitTokens {
            html = html.replacingOccurrences(of: k, with: v)
        }

        var replacements: [String: String] = [
            "<bodyColor>": textHex,
            "<rubyColor>": rubyHex,
            "<linkColor>": linkHex,
            "<marks-color>": marksHex,
            "<fontFamily>": fontFamily,
            "<latinRegular>": "WixMadeforText-Regular",
            "<latinMedium>": "WixMadeforText-Medium",
            "<latinSemiBold>": "WixMadeforText-SemiBold",
            "<myFontSize>": bodySizePx,
            "<fontSize>": bodySizePx,
            "<titleFontSize>": titleSizePx,
            "<furiganaSize>": "\(Int(prefs.furiganaSize))",
            "<initFuriganaLevel>": prefs.showFurigana ? "5" : "0",
            "<lineHeight>": String(format: "%.2f", prefs.lineHeight),
            "<myLetterSpacing>": String(format: "%.2f", prefs.letterSpacing),
            "<news_body>": bodyHTML,
            "<jlpt_body>": bodyHTML,
            "<mainColor>": textHex,
            "<subColor>": subHex,
            "<answerColor>": linkHex,
            "<mainFontSize>": bodySizePx,
            "<subFontSize>": subSizePx,
            "<answerFontSize>": bodySizePx,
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

        var extraCSS = """
        <style id="todaii-theme-override">
        :root { color-scheme: \(dark ? "dark" : "light"); }
        html, body {
            background-color: \(bgHex) !important;
            color: \(textHex) !important;
            margin: 0 !important;
            padding: 14px 16px 28px 16px !important;
            box-sizing: border-box;
            -webkit-text-size-adjust: 100%;
        }
        body p, body div, body li, body h1, body h2, body h3, body h4, body strong, body b, body em {
            color: inherit;
        }
        rt { color: \(rubyHex) !important; }
        a { color: \(linkHex); }
        .news-date, .news-source, li.other { color: \(subHex) !important; }
        .news-font { color: \(textHex) !important; background-color: \(cardHex) !important; }
        .level-intro { border-color: \(borderHex) !important; color: \(textHex) !important; }
        hr { border: none; border-top: 1px solid \(borderHex); margin: 14px 0; }
        img { max-width: 100%; height: auto; border-radius: 10px; }
        """

        if track == .chinese {
            extraCSS += """
            span.level1-1, span.level2-1 { text-decoration: underline; -webkit-text-decoration-color: #B682FE; text-decoration-color: #B682FE; }
            span.level1-2, span.level2-2 { text-decoration: underline; -webkit-text-decoration-color: #3B82F6; text-decoration-color: #3B82F6; }
            span.level1-3, span.level2-3 { text-decoration: underline; -webkit-text-decoration-color: #10B981; text-decoration-color: #10B981; }
            span.level1-4, span.level2-4 { text-decoration: underline; -webkit-text-decoration-color: #F59E0B; text-decoration-color: #F59E0B; }
            span.level1-5, span.level2-5 { text-decoration: underline; -webkit-text-decoration-color: #EC4899; text-decoration-color: #EC4899; }
            span.level1-6, span.level2-6 { text-decoration: underline; -webkit-text-decoration-color: #E74C3C; text-decoration-color: #E74C3C; }
            span.unknown { text-decoration: underline; -webkit-text-decoration-color: \(rubyHex); text-decoration-color: \(rubyHex); }
            """
        }

        if !prefs.showFurigana {
            extraCSS += "\nrt { display: none !important; visibility: hidden !important; }"
        }
        if !prefs.showUnderlines {
            extraCSS += """
            \nspan[class*="jlpt-"], span[class*="hsk-"], span[class*="tocfl-"],
            span[class*="level1-"], span[class*="level2-"], span[class*="topik-"],
            span[class*="toeic-"], span[class*="toefl-"], span[class*="ielts-"],
            span.unknown { text-decoration: none !important; }
            .level-intro { display: none !important; }
            """
        }
        extraCSS += "\n</style>"

        if let headEnd = html.range(of: "</head>", options: .caseInsensitive) {
            html.insert(contentsOf: extraCSS + "\n", at: headEnd.lowerBound)
        } else {
            html = extraCSS + html
        }

        return html
    }

    private func wrapFallbackHTML(bodyHTML: String, track: TodaiiTrack, isDark: Bool) -> String {
        let themes = MyThemes.shared
        let prefs = MyUserDefault.shared
        let bgHex = themes.webBackgroundHex(isDark: isDark)
        let textHex = themes.webTextHex(isDark: isDark)
        let rubyHex = themes.rubyHex(isDark: isDark)
        let linkHex = themes.linkHex(isDark: isDark)
        let borderHex = themes.webBorderHex(isDark: isDark)
        return """
        <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1.0">
        <style>
        :root { color-scheme: \(isDark ? "dark" : "light"); }
        html, body { background-color: \(bgHex); color: \(textHex); font-size: \(Int(prefs.fontSize))px; line-height: \(prefs.lineHeight); margin: 0; padding: 14px 16px 28px 16px; font-family: -apple-system, sans-serif; }
        a { color: \(linkHex); }
        rt { color: \(rubyHex); font-size: 0.6em; opacity: 0.85; \(prefs.showFurigana ? "" : "display: none;") }
        hr { border: none; border-top: 1px solid \(borderHex); margin: 14px 0; }
        img { max-width: 100%; height: auto; border-radius: 10px; }
        </style></head><body>\(bodyHTML)</body></html>
        """
    }
}
