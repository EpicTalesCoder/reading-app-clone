import AVFoundation
import Foundation

// Port of EasyJapaneseNews.AudioHelper + bundled answer_right.wav / answer_wrong.mp3 SFX
final class AudioHelper: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = AudioHelper()

    private var player: AVPlayer?
    private var sfxPlayer: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()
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
        if let s = urlString, !s.isEmpty, let url = resolveAudioURL(s, track: track) {
            let item = AVPlayerItem(url: url)
            let avPlayer = AVPlayer(playerItem: item)
            avPlayer.rate = MyUserDefault.shared.audioRate
            player = avPlayer
            avPlayer.play()
            onPlaybackStateChanged?(true)
            return
        }
        speak(text: fallbackText, track: track)
    }

    func speak(text: String, track: TodaiiTrack) {
        let cleaned = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        stop()
        configureSession()
        let utt = AVSpeechUtterance(string: cleaned)
        utt.voice = AVSpeechSynthesisVoice(language: track.defaultSpeechLocale)
        let r = MyUserDefault.shared.audioRate
        utt.rate = max(0.35, min(0.62, AVSpeechUtteranceDefaultSpeechRate * r))
        synthesizer.speak(utt)
        onPlaybackStateChanged?(true)
    }

    func setPlaybackRate(_ rate: Float) {
        MyUserDefault.shared.audioRate = rate
        if let p = player, p.rate > 0 {
            p.rate = rate
        }
    }

    func stop() {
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

    private func resolveAudioURL(_ raw: String, track: TodaiiTrack) -> URL? {
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") {
            return URL(string: raw)
        }
        return URL(string: track.audioBaseURL + raw)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        onPlaybackStateChanged?(false)
    }
}
