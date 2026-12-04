import Speech
import UIKit

// Port of EasyJapaneseNews Features/game/{ChooseGameVC, MatchGameVC} & EasyEnglishNews GameSpeakingVC
final class VocabGamesVC: UIViewController {
    private let words: [SavedWordRecord]
    private let track: TodaiiTrack
    private let modeSegment = UISegmentedControl(items: ["Quiz", "Speak Practice"])
    private let promptLabel = UILabel()
    private let statusLabel = UILabel()
    private let optionsStack = UIStackView()
    private var idx = 0

    private let audioEngine = AVAudioEngine()
    private var recognitionTask: SFSpeechRecognitionTask?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?

    init(words: [SavedWordRecord], track: TodaiiTrack) {
        self.words = words
        self.track = track
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Vocabulary Games"
        view.backgroundColor = MyThemes.shared.backgroundColor

        modeSegment.selectedSegmentIndex = 0
        modeSegment.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 13, weight: .semibold)], for: .normal)
        modeSegment.addTarget(self, action: #selector(modeChanged), for: .valueChanged)
        modeSegment.translatesAutoresizingMaskIntoConstraints = false

        promptLabel.font = MyThemes.shared.uiFont(size: 24, weight: .bold, track: track)
        promptLabel.textAlignment = .center
        promptLabel.numberOfLines = 0
        promptLabel.textColor = MyThemes.shared.textColor

        statusLabel.font = .systemFont(ofSize: 14, weight: .medium)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.textColor = MyThemes.shared.subtextColor

        optionsStack.axis = .vertical
        optionsStack.spacing = 10

        let container = UIStackView(arrangedSubviews: [promptLabel, optionsStack, statusLabel])
        container.axis = .vertical
        container.spacing = 18
        container.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(modeSegment)
        view.addSubview(container)
        NSLayoutConstraint.activate([
            modeSegment.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            modeSegment.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            modeSegment.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),

            container.topAnchor.constraint(equalTo: modeSegment.bottomAnchor, constant: 24),
            container.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            container.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20)
        ])

        renderRound()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopSpeech()
    }

    @objc private func modeChanged() {
        stopSpeech()
        renderRound()
    }

    private func renderRound() {
        optionsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        statusLabel.text = ""
        guard !words.isEmpty else { return }
        let target = words[idx % words.count]

        if modeSegment.selectedSegmentIndex == 0 {
            promptLabel.text = target.word
            AudioHelper.shared.speak(text: target.word, track: target.track)

            var choices = words.map { $0.mean.isEmpty ? $0.word : $0.mean }
            if choices.count < 2 { choices.append("Daily conversation phrase") }
            let targetMean = target.mean.isEmpty ? target.word : target.mean
            let distractors = Array(Set(choices).filter { $0 != targetMean }.prefix(3))
            let allOptions = ([targetMean] + distractors).shuffled()

            for opt in allOptions {
                var cfg = UIButton.Configuration.bordered()
                cfg.title = opt
                cfg.cornerStyle = .medium
                cfg.titleLineBreakMode = .byWordWrapping
                cfg.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
                cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                    var out = incoming
                    out.font = .systemFont(ofSize: 15, weight: .medium)
                    return out
                }
                let btn = UIButton(configuration: cfg, primaryAction: UIAction { [weak self] _ in
                    guard let self = self else { return }
                    let ok = (opt == targetMean)
                    AudioHelper.shared.playAnswerSFX(isCorrect: ok)
                    self.statusLabel.text = ok ? "Correct! Moving to next word..." : "Correct meaning: \(targetMean)"
                    self.statusLabel.textColor = ok ? UIColor.todaiiHex("#16A34A") : UIColor.todaiiHex("#DC2626")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                        self.idx += 1
                        self.renderRound()
                    }
                })
                optionsStack.addArrangedSubview(btn)
            }
        } else {
            promptLabel.text = "Speak: \(target.word)\n\(target.mean)"
            var micCfg = UIButton.Configuration.filled()
            micCfg.title = "Start / Stop Speaking Check"
            micCfg.baseBackgroundColor = track.tintColor
            micCfg.cornerStyle = .medium
            micCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = .systemFont(ofSize: 15, weight: .semibold)
                return out
            }
            let micBtn = UIButton(configuration: micCfg, primaryAction: UIAction { [weak self] _ in
                self?.toggleSpeechCheck(target: target)
            })
            var nextCfg = UIButton.Configuration.bordered()
            nextCfg.title = "Next Word"
            nextCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = .systemFont(ofSize: 15, weight: .semibold)
                return out
            }
            let nextBtn = UIButton(configuration: nextCfg, primaryAction: UIAction { [weak self] _ in
                self?.stopSpeech()
                self?.idx += 1
                self?.renderRound()
            })
            optionsStack.addArrangedSubview(micBtn)
            optionsStack.addArrangedSubview(nextBtn)
        }
    }

    private func toggleSpeechCheck(target: SavedWordRecord) {
        if audioEngine.isRunning {
            stopSpeech()
            return
        }
        SFSpeechRecognizer.requestAuthorization { [weak self] auth in
            DispatchQueue.main.async {
                guard let self = self, auth == .authorized else {
                    self?.statusLabel.text = "Grant Microphone & Speech permission in Settings to score speaking."
                    return
                }
                self.startListening(target: target)
            }
        }
    }

    private func startListening(target: SavedWordRecord) {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: target.track.defaultSpeechLocale)),
              recognizer.isAvailable else {
            statusLabel.text = "Speech recognizer unavailable on this runtime."
            return
        }
        let req = SFSpeechAudioBufferRecognitionRequest()
        recognitionRequest = req
        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buf, _ in
            req.append(buf)
        }
        audioEngine.prepare()
        try? audioEngine.start()
        statusLabel.text = "Listening (\(target.track.defaultSpeechLocale))..."

        recognitionTask = recognizer.recognitionTask(with: req) { [weak self] res, _ in
            guard let self = self, let spoken = res?.bestTranscription.formattedString else { return }
            let matched = spoken.localizedCaseInsensitiveContains(target.word)
            self.statusLabel.text = "Heard: \"\(spoken)\" " + (matched ? "✅ Matched!" : "")
            if matched {
                AudioHelper.shared.playAnswerSFX(isCorrect: true)
            }
        }
    }

    private func stopSpeech() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
    }
}
