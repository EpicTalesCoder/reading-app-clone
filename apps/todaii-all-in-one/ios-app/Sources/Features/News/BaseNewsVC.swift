import UIKit

// Port of EasyJapaneseNews.NewsVC (0x23c5350), EasyChineseNews.BaseNewsVC (0x101166468),
// EasyKoreanNews.BaseNewsVC (0x101150d58), EasyEnglishNews.NewsVC
final class BaseNewsVC: BaseVC, UITableViewDataSource, UITableViewDelegate {
    private let difficultySegment = UISegmentedControl(items: ["Easy News", "Difficult", "Saved"])
    private let filterSummaryLabel = UILabel()
    private let tableView = UITableView()
    private let refreshControl = UIRefreshControl()
    private let loadingSpinner = UIActivityIndicatorView(style: .medium)

    private var articles: [News] = []
    private var selectedTopic = "All"
    private var currentPage = 1
    private var isLoadingFeed = false
    private var hasMorePages = true
    private var isOfflineFallback = false
    private var feedRequestID = UUID()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadFeed()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if difficultySegment.selectedSegmentIndex == 2 {
            loadFeed()
        }
    }

    override func onTrackChanged(_ track: TodaiiTrack) {
        selectedTopic = "All"
        updateHeaderTitle(for: track)
        loadFeed()
    }

    override func applyTheme() {
        super.applyTheme()
        filterSummaryLabel.textColor = MyThemes.shared.subtextColor
        tableView.reloadData()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyTheme()
        }
    }

    private func updateHeaderTitle(for track: TodaiiTrack) {
        navigationItem.title = "Todaii \(track.displayName)"
        let offlineTag = isOfflineFallback ? " · Offline" : ""
        filterSummaryLabel.text = "\(track.nativeSubtitle) · \(selectedTopic)\(offlineTag)"
    }

    private func setupUI() {
        let track = TodaiiTrackManager.shared.currentTrack
        updateHeaderTitle(for: track)

        let searchItem = UIBarButtonItem(barButtonSystemItem: .search, target: self, action: #selector(openSearch))
        let filterItem = UIBarButtonItem(image: UIImage(systemName: "line.3.horizontal.decrease.circle"), style: .plain, target: self, action: #selector(openFilter))
        let myReadingItem = UIBarButtonItem(image: UIImage(systemName: "doc.text.magnifyingglass"), style: .plain, target: self, action: #selector(openMyReading))
        navigationItem.rightBarButtonItems = [searchItem, filterItem, myReadingItem]

        difficultySegment.selectedSegmentIndex = 0
        difficultySegment.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 13, weight: .semibold)], for: .normal)
        difficultySegment.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        difficultySegment.translatesAutoresizingMaskIntoConstraints = false

        filterSummaryLabel.font = .systemFont(ofSize: 12, weight: .medium)
        filterSummaryLabel.textColor = MyThemes.shared.subtextColor
        filterSummaryLabel.numberOfLines = 1
        filterSummaryLabel.lineBreakMode = .byTruncatingTail
        filterSummaryLabel.adjustsFontSizeToFitWidth = true
        filterSummaryLabel.minimumScaleFactor = 0.85
        filterSummaryLabel.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(NewsCell.self, forCellReuseIdentifier: "NewsCell")
        tableView.refreshControl = refreshControl
        refreshControl.addTarget(self, action: #selector(refreshPulled), for: .valueChanged)
        tableView.translatesAutoresizingMaskIntoConstraints = false

        loadingSpinner.hidesWhenStopped = true
        loadingSpinner.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(difficultySegment)
        view.addSubview(filterSummaryLabel)
        view.addSubview(tableView)
        view.addSubview(loadingSpinner)

        NSLayoutConstraint.activate([
            difficultySegment.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            difficultySegment.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: TodaiiMetrics.horizontalPadding),
            difficultySegment.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -TodaiiMetrics.horizontalPadding),

            filterSummaryLabel.topAnchor.constraint(equalTo: difficultySegment.bottomAnchor, constant: 6),
            filterSummaryLabel.leadingAnchor.constraint(equalTo: difficultySegment.leadingAnchor),
            filterSummaryLabel.trailingAnchor.constraint(equalTo: difficultySegment.trailingAnchor),

            tableView.topAnchor.constraint(equalTo: filterSummaryLabel.bottomAnchor, constant: 4),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            loadingSpinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingSpinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    @objc private func segmentChanged() { loadFeed() }
    @objc private func refreshPulled() { loadFeed() }

    @objc private func openSearch() {
        navigationController?.pushViewController(SearchNewsVC(track: TodaiiTrackManager.shared.currentTrack), animated: true)
    }

    @objc private func openFilter() {
        let track = TodaiiTrackManager.shared.currentTrack
        let picker = FilterNewsPicker(track: track, selectedTopic: selectedTopic) { [weak self] topic in
            self?.selectedTopic = topic
            self?.updateHeaderTitle(for: track)
            self?.loadFeed()
        }
        let nav = UINavigationController(rootViewController: picker)
        present(nav, animated: true)
    }

    @objc private func openMyReading() {
        navigationController?.pushViewController(MyReadingVC(track: TodaiiTrackManager.shared.currentTrack), animated: true)
    }

    private func loadFeed(page: Int = 1) {
        let track = TodaiiTrackManager.shared.currentTrack
        let idx = difficultySegment.selectedSegmentIndex
        if idx == 2 {
            feedRequestID = UUID()
            isLoadingFeed = false
            hasMorePages = false
            isOfflineFallback = false
            updateHeaderTitle(for: track)
            articles = Storage.shared.favoriteNews(for: track)
            refreshControl.endRefreshing()
            loadingSpinner.stopAnimating()
            tableView.reloadData()
            return
        }

        if page == 1 {
            currentPage = 1
            hasMorePages = true
            isOfflineFallback = false
            if articles.isEmpty && !refreshControl.isRefreshing {
                loadingSpinner.startAnimating()
            }
        } else if isLoadingFeed || !hasMorePages || isOfflineFallback {
            return
        }

        isLoadingFeed = true
        let reqID = UUID()
        feedRequestID = reqID
        let isDifficult = (idx == 1)
        let topicParam = selectedTopic == "All" ? "" : selectedTopic.lowercased()
        let beforeTs = (page > 1) ? articles.last?.cursorKey : nil

        Task {
            do {
                let remote = try await TodaiiUnifiedAPIClient.shared.fetchNews(
                    track: track,
                    isDifficult: isDifficult,
                    page: page,
                    topic: topicParam,
                    beforeTimestamp: beforeTs
                )
                await MainActor.run {
                    guard reqID == self.feedRequestID else { return }
                    self.isLoadingFeed = false
                    self.refreshControl.endRefreshing()
                    self.loadingSpinner.stopAnimating()
                    self.isOfflineFallback = false
                    self.currentPage = page
                    if page == 1 {
                        self.articles = remote
                    } else {
                        var existing = Set(self.articles.map { $0.id })
                        let fresh = remote.filter { existing.insert($0.id).inserted }
                        self.articles.append(contentsOf: fresh)
                        if fresh.isEmpty { self.hasMorePages = false }
                    }
                    if remote.count < 5 { self.hasMorePages = false }
                    self.updateHeaderTitle(for: track)
                    self.tableView.reloadData()
                }
            } catch {
                await MainActor.run {
                    guard reqID == self.feedRequestID else { return }
                    self.isLoadingFeed = false
                    self.refreshControl.endRefreshing()
                    self.loadingSpinner.stopAnimating()
                    if page == 1 {
                        self.isOfflineFallback = true
                        self.hasMorePages = false
                        self.articles = OfflineLookupCoordinator.shared.fallbackNews(for: track, isDifficult: isDifficult)
                        self.updateHeaderTitle(for: track)
                        self.tableView.reloadData()
                    } else {
                        self.hasMorePages = false
                    }
                }
            }
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        articles.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "NewsCell", for: indexPath) as! NewsCell
        cell.configure(with: articles[indexPath.row], track: TodaiiTrackManager.shared.currentTrack)
        return cell
    }

    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        if indexPath.row >= articles.count - 3 && !isLoadingFeed && hasMorePages && difficultySegment.selectedSegmentIndex != 2 {
            loadFeed(page: currentPage + 1)
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let track = TodaiiTrackManager.shared.currentTrack
        let item = articles[indexPath.row]
        let detailVC = DetailNewsVC(news: item, track: track)
        detailVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(detailVC, animated: true)
    }
}
