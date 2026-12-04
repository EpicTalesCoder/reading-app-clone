import AVFoundation
import Foundation

// Port of EasyJapaneseNews.AudioHelper + bundled answer_right.wav / answer_wrong.mp3 SFX
final class AudioHelper: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = AudioHelper()

    private var player: AVPlayer?
    private var sfxPlayer: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()
    private var playerObservers: [NSObjectProtocol] = []
    var onPlaybackStateChanged: ((Bool) -> Void)?

    var isPlaying: Bool {
        if let p = player, p.rate != 0 { return true }
        return synthesizer.isSpeaking
    }

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
    }

    func playAudioURL(_ urlString: String?, fallbackText: String, track: TodaiiTrack) {
        stop()
        configureSession()
        if let s = urlString, !s.isEmpty, let url = Self.resolveAudioURL(s, track: track) {
            let item = AVPlayerItem(url: url)
            let avPlayer = AVPlayer(playerItem: item)
            player = avPlayer
            let endObs = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                self?.player = nil
                self?.onPlaybackStateChanged?(false)
            }
            let failObs = NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                self?.speak(text: fallbackText, track: track)
            }
            playerObservers = [endObs, failObs]
            avPlayer.play()
            avPlayer.rate = MyUserDefault.shared.audioRate
            onPlaybackStateChanged?(true)
            return
        }
        speak(text: fallbackText, track: track)
    }

    func speak(text: String, track: TodaiiTrack) {
        let cleaned = String(
            text.todaiiPlainText
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .prefix(500)
        )
        guard !cleaned.isEmpty else { return }
        let run = { [weak self] in
            guard let self = self else { return }
            self.stopInternal()
            self.configureSession()
            let utt = AVSpeechUtterance(string: cleaned)
            utt.voice = AVSpeechSynthesisVoice(language: track.defaultSpeechLocale)
            let r = MyUserDefault.shared.audioRate
            utt.rate = max(0.35, min(0.62, AVSpeechUtteranceDefaultSpeechRate * r))
            self.synthesizer.speak(utt)
            self.onPlaybackStateChanged?(true)
        }
        if Thread.isMainThread {
            run()
        } else {
            DispatchQueue.main.async(execute: run)
        }
    }

    func setPlaybackRate(_ rate: Float) {
        MyUserDefault.shared.audioRate = rate
        if let p = player, p.rate > 0 {
            p.rate = rate
        }
    }

    func stop() {
        if Thread.isMainThread {
            stopInternal()
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.stopInternal()
            }
        }
    }

    private func stopInternal() {
        for obs in playerObservers {
            NotificationCenter.default.removeObserver(obs)
        }
        playerObservers.removeAll()
        player?.pause()
        player = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        onPlaybackStateChanged?(false)
    }

    func playAnswerSFX(isCorrect: Bool) {
        let name = isCorrect ? "answer_right" : "answer_wrong"
        let ext = isCorrect ? "wav" : "mp3"
        let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Audio")
            ?? Bundle.main.url(forResource: name, withExtension: ext)
        guard let url = url else { return }
        configureSession()
        sfxPlayer = try? AVAudioPlayer(contentsOf: url)
        sfxPlayer?.play()
    }

    static func resolveAudioURL(_ raw: String, track: TodaiiTrack) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return URL(string: trimmed)
        }
        var cleanPath = trimmed.hasPrefix("/") ? String(trimmed.dropFirst()) : trimmed
        let base = track.audioBaseURL
        if base.hasSuffix("/audios/") && cleanPath.hasPrefix("audios/") {
            cleanPath = String(cleanPath.dropFirst("audios/".count))
        }
        return URL(string: base + cleanPath)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        onPlaybackStateChanged?(false)
    }
}
