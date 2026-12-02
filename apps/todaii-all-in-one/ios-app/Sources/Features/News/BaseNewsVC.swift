import UIKit

// Port of EasyJapaneseNews.NewsVC (0x23c5350), EasyChineseNews.BaseNewsVC (0x101166468),
// EasyKoreanNews.BaseNewsVC (0x101150d58), EasyEnglishNews.NewsVC
final class BaseNewsVC: BaseVC, UITableViewDataSource, UITableViewDelegate {
    private let difficultySegment = UISegmentedControl(items: ["Easy News", "Difficult", "Saved"])
    private let filterSummaryLabel = UILabel()
    private let tableView = UITableView()
    private let refreshControl = UIRefreshControl()

    private var articles: [News] = []
    private var selectedTopic = "All"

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

    private func updateHeaderTitle(for track: TodaiiTrack) {
        navigationItem.title = "Todaii \(track.displayName)"
        filterSummaryLabel.text = "Track: \(track.nativeSubtitle) · Topic: \(selectedTopic)"
    }

    private func setupUI() {
        let track = TodaiiTrackManager.shared.currentTrack
        updateHeaderTitle(for: track)

        let searchItem = UIBarButtonItem(barButtonSystemItem: .search, target: self, action: #selector(openSearch))
        let filterItem = UIBarButtonItem(image: UIImage(systemName: "line.3.horizontal.decrease.circle"), style: .plain, target: self, action: #selector(openFilter))
        let myReadingItem = UIBarButtonItem(image: UIImage(systemName: "doc.text.magnifyingglass"), style: .plain, target: self, action: #selector(openMyReading))
        navigationItem.rightBarButtonItems = [searchItem, filterItem, myReadingItem]

        difficultySegment.selectedSegmentIndex = 0
        difficultySegment.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        difficultySegment.translatesAutoresizingMaskIntoConstraints = false

        filterSummaryLabel.font = .systemFont(ofSize: 12, weight: .medium)
        filterSummaryLabel.textColor = MyThemes.shared.subtextColor
        filterSummaryLabel.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(NewsCell.self, forCellReuseIdentifier: "NewsCell")
        tableView.refreshControl = refreshControl
        refreshControl.addTarget(self, action: #selector(refreshPulled), for: .valueChanged)
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(difficultySegment)
        view.addSubview(filterSummaryLabel)
        view.addSubview(tableView)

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
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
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

    private func loadFeed() {
        let track = TodaiiTrackManager.shared.currentTrack
        updateHeaderTitle(for: track)
        let idx = difficultySegment.selectedSegmentIndex
        if idx == 2 {
            articles = Storage.shared.favoriteNews(for: track)
            refreshControl.endRefreshing()
            tableView.reloadData()
            return
        }

        let isDifficult = (idx == 1)
        let topicParam = selectedTopic == "All" ? "" : selectedTopic.lowercased()
        Task {
            do {
                let remote = try await TodaiiUnifiedAPIClient.shared.fetchNews(track: track, isDifficult: isDifficult, page: 1, topic: topicParam)
                await MainActor.run {
                    self.refreshControl.endRefreshing()
                    self.articles = remote
                    self.tableView.reloadData()
                }
            } catch {
                let fallback = OfflineLookupCoordinator.shared.fallbackNews(for: track, isDifficult: isDifficult)
                await MainActor.run {
                    self.refreshControl.endRefreshing()
                    self.articles = fallback
                    self.tableView.reloadData()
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

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let track = TodaiiTrackManager.shared.currentTrack
        let item = articles[indexPath.row]
        let detailVC = DetailNewsVC(news: item, track: track)
        detailVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(detailVC, animated: true)
    }
}
