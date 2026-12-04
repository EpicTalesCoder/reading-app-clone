import UIKit
import Vision
import WebKit

// Port of EasyJapaneseNews.DictNewVC (0x23b4610), HandWriteNewView, EasyChineseNews.DictVC (0x101176290)
// Includes Word Lookup, Japanese Conjugation Table, Hanzi/Kanji Stroke Writer, Handwriting Draw Canvas, and Vision OCR
final class DictHubVC: BaseVC, UISearchBarDelegate, UITableViewDataSource, UITableViewDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    private let searchBar = UISearchBar()
    private let toolsBar = UISegmentedControl(items: ["Dictionary", "Handwriting", "Stroke / Conj"])
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let drawContainer = UIView()
    private let drawCanvas = HandwritingCanvasView()
    private let candidatesStack = UIStackView()
    private let strokeWebView = WKWebView()

    private var results: [UnifiedDictEntry] = []
    private var conjugation: ConjugationRuleInfo?

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        refreshRecent()
    }

    override func onTrackChanged(_ track: TodaiiTrack) {
        updateTitle(track)
        results = []
        conjugation = nil
        refreshRecent()
    }

    override func applyTheme() {
        super.applyTheme()
        drawCanvas.backgroundColor = MyThemes.shared.cardBackgroundColor
        drawCanvas.layer.borderColor = MyThemes.shared.borderColor.resolvedColor(with: traitCollection).cgColor
        strokeWebView.isOpaque = false
        strokeWebView.backgroundColor = MyThemes.shared.backgroundColor
        tableView.reloadData()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyTheme()
        }
    }

    private func updateTitle(_ track: TodaiiTrack) {
        navigationItem.title = "\(track.displayName) Dictionary"
    }

    private func setupUI() {
        let track = TodaiiTrackManager.shared.currentTrack
        updateTitle(track)

        let ocrBtn = UIBarButtonItem(image: UIImage(systemName: "camera.viewfinder"), style: .plain, target: self, action: #selector(openVisionOCR))
        navigationItem.rightBarButtonItem = ocrBtn

        searchBar.delegate = self
        searchBar.placeholder = "Search word, kanji/hanzi, pinyin/romaji..."
        searchBar.translatesAutoresizingMaskIntoConstraints = false

        toolsBar.selectedSegmentIndex = 0
        toolsBar.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
        toolsBar.addTarget(self, action: #selector(modeChanged), for: .valueChanged)
        toolsBar.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        setupDrawCanvas()
        strokeWebView.isHidden = true
        strokeWebView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(searchBar)
        view.addSubview(toolsBar)
        view.addSubview(tableView)
        view.addSubview(drawContainer)
        view.addSubview(strokeWebView)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),

            toolsBar.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 6),
            toolsBar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            toolsBar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),

            tableView.topAnchor.constraint(equalTo: toolsBar.bottomAnchor, constant: 6),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            drawContainer.topAnchor.constraint(equalTo: toolsBar.bottomAnchor, constant: 8),
            drawContainer.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            drawContainer.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            drawContainer.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

            strokeWebView.topAnchor.constraint(equalTo: toolsBar.bottomAnchor, constant: 8),
            strokeWebView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            strokeWebView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            strokeWebView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
    }

    private func setupDrawCanvas() {
        drawContainer.isHidden = true
        drawContainer.translatesAutoresizingMaskIntoConstraints = false

        drawCanvas.backgroundColor = MyThemes.shared.cardBackgroundColor
        drawCanvas.layer.cornerRadius = 14
        drawCanvas.layer.borderWidth = 1
        drawCanvas.layer.borderColor = MyThemes.shared.borderColor.cgColor
        drawCanvas.translatesAutoresizingMaskIntoConstraints = false
        drawCanvas.onStrokeEnded = { [weak self] strokes in
            self?.recognizeHandwriting(strokes)
        }

        candidatesStack.axis = .horizontal
        candidatesStack.spacing = 8
        candidatesStack.distribution = .fillEqually
        candidatesStack.translatesAutoresizingMaskIntoConstraints = false

        var clearCfg = UIButton.Configuration.bordered()
        clearCfg.title = "Clear Canvas"
        clearCfg.cornerStyle = .medium
        let clearBtn = UIButton(configuration: clearCfg, primaryAction: UIAction { [weak self] _ in
            self?.drawCanvas.clear()
            self?.candidatesStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        })
        clearBtn.translatesAutoresizingMaskIntoConstraints = false

        drawContainer.addSubview(candidatesStack)
        drawContainer.addSubview(drawCanvas)
        drawContainer.addSubview(clearBtn)
        NSLayoutConstraint.activate([
            candidatesStack.topAnchor.constraint(equalTo: drawContainer.topAnchor),
            candidatesStack.leadingAnchor.constraint(equalTo: drawContainer.leadingAnchor),
            candidatesStack.trailingAnchor.constraint(equalTo: drawContainer.trailingAnchor),
            candidatesStack.heightAnchor.constraint(equalToConstant: 40),

            drawCanvas.topAnchor.constraint(equalTo: candidatesStack.bottomAnchor, constant: 8),
            drawCanvas.leadingAnchor.constraint(equalTo: drawContainer.leadingAnchor),
            drawCanvas.trailingAnchor.constraint(equalTo: drawContainer.trailingAnchor),
            drawCanvas.bottomAnchor.constraint(equalTo: clearBtn.topAnchor, constant: -8),

            clearBtn.leadingAnchor.constraint(equalTo: drawContainer.leadingAnchor),
            clearBtn.trailingAnchor.constraint(equalTo: drawContainer.trailingAnchor),
            clearBtn.bottomAnchor.constraint(equalTo: drawContainer.bottomAnchor),
            clearBtn.heightAnchor.constraint(equalToConstant: 42)
        ])
    }

    @objc private func modeChanged() {
        let idx = toolsBar.selectedSegmentIndex
        tableView.isHidden = (idx == 1) || (idx == 2 && TodaiiTrackManager.shared.currentTrack == .chinese)
        drawContainer.isHidden = (idx != 1)
        let isStrokeWeb = (idx == 2 && TodaiiTrackManager.shared.currentTrack == .chinese)
        strokeWebView.isHidden = !isStrokeWeb
        if idx == 2 {
            loadStrokeOrConjugation()
        } else {
            tableView.reloadData()
        }
    }

    private func loadStrokeOrConjugation() {
        let track = TodaiiTrackManager.shared.currentTrack
        let q = (searchBar.text?.isEmpty == false ? searchBar.text! : (track == .chinese ? "爱" : "読む"))
        if track == .chinese {
            if let url = Bundle.main.url(forResource: "hanzi-writer", withExtension: "html", subdirectory: "WebTemplates/chinese") {
                strokeWebView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                    let charStr = String(q.prefix(1))
                    self?.strokeWebView.evaluateJavaScript("if(window.renderChar){renderChar('\(charStr)');}", completionHandler: nil)
                }
            }
        } else if track == .japanese {
            conjugation = OfflineJapaneseLookup.shared.conjugate(verb: q)
            tableView.reloadData()
        } else {
            NotificationBanner.show(title: "Stroke / Conjugation applies to Chinese & Japanese tracks", in: self)
        }
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        guard let q = searchBar.text?.trimmingCharacters(in: .whitespacesAndNewlines), !q.isEmpty else { return }
        performSearch(q)
    }

    private func performSearch(_ query: String) {
        let track = TodaiiTrackManager.shared.currentTrack
        Storage.shared.addSearchHistory(word: query, track: track)
        Task {
            let hits = await TodaiiUnifiedAPIClient.shared.searchDictionary(query: query, track: track)
            await MainActor.run {
                self.results = hits
                if self.toolsBar.selectedSegmentIndex == 2 {
                    self.loadStrokeOrConjugation()
                }
                self.tableView.reloadData()
            }
        }
    }

    private func refreshRecent() {
        tableView.reloadData()
    }

    private func recognizeHandwriting(_ strokes: [[[Int]]]) {
        let track = TodaiiTrackManager.shared.currentTrack
        Task {
            let candidates = (try? await TodaiiUnifiedAPIClient.shared.recognizeHandwriting(strokes: strokes, track: track)) ?? []
            await MainActor.run {
                self.candidatesStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
                for cand in candidates.prefix(5) {
                    var cfg = UIButton.Configuration.bordered()
                    cfg.title = cand
                    cfg.titleLineBreakMode = .byClipping
                    cfg.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 6, bottom: 6, trailing: 6)
                    cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                        var out = incoming
                        out.font = .systemFont(ofSize: 15, weight: .semibold)
                        return out
                    }
                    let b = UIButton(configuration: cfg, primaryAction: UIAction { [weak self] _ in
                        self?.searchBar.text = cand
                        self?.toolsBar.selectedSegmentIndex = 0
                        self?.modeChanged()
                        self?.performSearch(cand)
                    })
                    self.candidatesStack.addArrangedSubview(b)
                }
            }
        }
    }

    // MARK: - Apple Vision OCR
    @objc private func openVisionOCR() {
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        present(picker, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        guard let image = info[.originalImage] as? UIImage, let cg = image.cgImage else { return }
        let track = TodaiiTrackManager.shared.currentTrack
        let request = VNRecognizeTextRequest { [weak self] req, _ in
            guard let self = self else { return }
            let observations = req.results as? [VNRecognizedTextObservation] ?? []
            let joined = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
            DispatchQueue.main.async {
                self.searchBar.text = joined
                self.performSearch(joined)
            }
        }
        request.recognitionLevel = .accurate
        request.recognitionLanguages = track.visionOCRLanguages
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        DispatchQueue.global(qos: .userInitiated).async {
            try? handler.perform([request])
        }
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if toolsBar.selectedSegmentIndex == 2, let conj = conjugation {
            return "Conjugation: \(conj.dictionaryForm) [\(conj.verbClass)]"
        }
        return results.isEmpty ? "Recent History" : "Dictionary Matches"
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if toolsBar.selectedSegmentIndex == 2 {
            return conjugation?.forms.count ?? 0
        }
        if !results.isEmpty { return results.count }
        return Storage.shared.recentSearches(for: TodaiiTrackManager.shared.currentTrack).count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let track = TodaiiTrackManager.shared.currentTrack
        let cell = tableView.dequeueReusableCell(withIdentifier: "DictCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "DictCell")
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.textLabel?.textColor = MyThemes.shared.textColor
        cell.detailTextLabel?.textColor = MyThemes.shared.subtextColor

        if toolsBar.selectedSegmentIndex == 2, let form = conjugation?.forms[indexPath.row] {
            cell.textLabel?.text = form.value
            cell.detailTextLabel?.text = form.name
            return cell
        }
        if !results.isEmpty {
            let e = results[indexPath.row]
            cell.textLabel?.text = e.phonetic.isEmpty ? e.word : "\(e.word)  [\(e.phonetic)]"
            cell.detailTextLabel?.text = e.mean
            return cell
        }
        let history = Storage.shared.recentSearches(for: track)
        cell.textLabel?.text = history[indexPath.row]
        cell.detailTextLabel?.text = "Tap to search again"
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let track = TodaiiTrackManager.shared.currentTrack
        if toolsBar.selectedSegmentIndex == 2, let form = conjugation?.forms[indexPath.row] {
            AudioHelper.shared.speak(text: form.value, track: track)
            return
        }
        if !results.isEmpty {
            let e = results[indexPath.row]
            AudioHelper.shared.speak(text: e.word, track: track)
            Storage.shared.saveWord(e)
            NotificationBanner.show(title: "Saved '\(e.word)' to Notebook", in: self)
        } else {
            let q = Storage.shared.recentSearches(for: track)[indexPath.row]
            searchBar.text = q
            performSearch(q)
        }
    }
}

private final class HandwritingCanvasView: UIView {
    private var strokes: [[[Int]]] = []
    private var curX: [Int] = []
    private var curY: [Int] = []
    private let path = UIBezierPath()
    var onStrokeEnded: (([[[Int]]]) -> Void)?

    func clear() {
        strokes.removeAll()
        path.removeAllPoints()
        setNeedsDisplay()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let pt = touches.first?.location(in: self) else { return }
        curX = [Int(pt.x)]
        curY = [Int(pt.y)]
        path.move(to: pt)
        setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let pt = touches.first?.location(in: self) else { return }
        curX.append(Int(pt.x))
        curY.append(Int(pt.y))
        path.addLine(to: pt)
        setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if !curX.isEmpty {
            strokes.append([curX, curY, []])
            onStrokeEnded?(strokes)
        }
    }

    override func draw(_ rect: CGRect) {
        TodaiiTrackManager.shared.currentTrack.tintColor.setStroke()
        path.lineWidth = 4
        path.lineCapStyle = .round
        path.stroke()
    }
}
