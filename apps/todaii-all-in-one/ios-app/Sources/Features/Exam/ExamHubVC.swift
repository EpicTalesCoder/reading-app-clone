import UIKit

// Port of EasyJapaneseNews.JLPTNewVC (0x23eb348) / LessonVC (0x23b8470),
// EasyChineseNews.HskListVC (0x10117c720), EasyKoreanNews.HskListVC (0x101165638) TOPIK, & English Exams
final class ExamHubVC: BaseVC, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    override func viewDidLoad() {
        super.viewDidLoad()
        updateTitle()
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        view.addSubview(tableView)
        tableView.pinEdges(to: view.safeAreaLayoutGuide)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    override func onTrackChanged(_ track: TodaiiTrack) {
        updateTitle()
        tableView.reloadData()
    }

    override func applyTheme() {
        super.applyTheme()
        tableView.reloadData()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyTheme()
        }
    }

    private func updateTitle() {
        navigationItem.title = TodaiiTrackManager.shared.currentTrack.examSectionTitle
    }

    func numberOfSections(in tableView: UITableView) -> Int { 2 }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let track = TodaiiTrackManager.shared.currentTrack
        return section == 0 ? "\(track.examSectionTitle) Practice Sets" : "Recent Attempts"
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let track = TodaiiTrackManager.shared.currentTrack
        if section == 0 { return track.examLevels.count }
        return max(1, Storage.shared.recentExamHistory(for: track).count)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let track = TodaiiTrackManager.shared.currentTrack
        let cell = tableView.dequeueReusableCell(withIdentifier: "ExamCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "ExamCell")
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.textLabel?.textColor = MyThemes.shared.textColor
        cell.detailTextLabel?.textColor = MyThemes.shared.subtextColor

        if indexPath.section == 0 {
            let lvl = track.examLevels[indexPath.row]
            cell.textLabel?.text = lvl.title
            cell.textLabel?.font = .systemFont(ofSize: 16, weight: .bold)
            cell.detailTextLabel?.text = lvl.subtitle
            cell.accessoryType = .disclosureIndicator
        } else {
            let hist = Storage.shared.recentExamHistory(for: track)
            if hist.isEmpty {
                cell.textLabel?.text = "No completed tests yet"
                cell.detailTextLabel?.text = "Tap any exam above to start practicing"
                cell.accessoryType = .none
            } else {
                let row = hist[indexPath.row]
                cell.textLabel?.text = "\(row.title) — \(row.score)%"
                cell.detailTextLabel?.text = row.passed ? "PASSED" : "Review recommended"
                cell.accessoryType = .none
            }
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.section == 0 else { return }
        let track = TodaiiTrackManager.shared.currentTrack
        let lvl = track.examLevels[indexPath.row]
        let pkg = OfflineLookupCoordinator.shared.fallbackExamPackage(track: track, levelId: lvl.id, title: lvl.title)
        let runner = ExamRunnerVC(package: pkg)
        runner.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(runner, animated: true)
    }
}

private final class ExamRunnerVC: UIViewController {
    private let package: UnifiedExamPackage
    private var currentIndex = 0
    private var correctCount = 0

    private let progressLabel = UILabel()
    private let promptLabel = UILabel()
    private let feedbackLabel = UILabel()
    private let optionsStack = UIStackView()

    init(package: UnifiedExamPackage) {
        self.package = package
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = package.title
        view.backgroundColor = MyThemes.shared.backgroundColor

        progressLabel.font = .systemFont(ofSize: 13, weight: .bold)
        progressLabel.textColor = package.track.tintColor

        promptLabel.font = MyThemes.shared.uiFont(size: 19, weight: .semibold, track: package.track)
        promptLabel.textColor = MyThemes.shared.textColor
        promptLabel.numberOfLines = 0

        feedbackLabel.font = .systemFont(ofSize: 14, weight: .regular)
        feedbackLabel.textColor = MyThemes.shared.subtextColor
        feedbackLabel.numberOfLines = 0

        optionsStack.axis = .vertical
        optionsStack.spacing = 10

        let container = UIStackView(arrangedSubviews: [progressLabel, promptLabel, optionsStack, feedbackLabel])
        container.axis = .vertical
        container.spacing = 16
        container.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(container)

        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            container.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 18),
            container.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -18)
        ])
        renderQuestion()
    }

    private func renderQuestion() {
        optionsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        feedbackLabel.text = ""
        guard currentIndex < package.questions.count else {
            finishExam()
            return
        }
        let q = package.questions[currentIndex]
        progressLabel.text = "\(q.sectionTitle) · Question \(currentIndex + 1) / \(package.questions.count)"
        promptLabel.text = q.prompt

        for (idx, opt) in q.options.enumerated() {
            var cfg = UIButton.Configuration.bordered()
            cfg.title = opt
            cfg.baseForegroundColor = MyThemes.shared.textColor
            cfg.cornerStyle = .medium
            cfg.titleLineBreakMode = .byWordWrapping
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = .systemFont(ofSize: 15, weight: .medium)
                return out
            }
            let btn = UIButton(configuration: cfg, primaryAction: UIAction { [weak self] _ in
                self?.answerTapped(idx)
            })
            optionsStack.addArrangedSubview(btn)
        }
    }

    private func answerTapped(_ idx: Int) {
        let q = package.questions[currentIndex]
        let isCorrect = (idx == q.correctIndex)
        if isCorrect { correctCount += 1 }
        AudioHelper.shared.playAnswerSFX(isCorrect: isCorrect)
        feedbackLabel.text = (isCorrect ? "Correct! " : "Answer: \(q.options[q.correctIndex]). ") + q.explanation
        feedbackLabel.textColor = isCorrect ? UIColor.todaiiHex("#16A34A") : UIColor.todaiiHex("#DC2626")

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { [weak self] in
            guard let self = self else { return }
            self.currentIndex += 1
            self.renderQuestion()
        }
    }

    private func finishExam() {
        let total = max(1, package.questions.count)
        let pct = Int(round(Double(correctCount) * 100.0 / Double(total)))
        let passed = pct >= 60
        Storage.shared.saveExamResult(examId: package.id, title: package.title, score: pct, passed: passed, track: package.track)

        progressLabel.text = passed ? "EXAM PASSED" : "EXAM COMPLETE"
        promptLabel.text = "\(package.title)\nScore: \(pct)% (\(correctCount)/\(total))"
        feedbackLabel.text = "Saved to your \(package.track.displayName) exam history."
        feedbackLabel.textColor = MyThemes.shared.subtextColor
    }
}
