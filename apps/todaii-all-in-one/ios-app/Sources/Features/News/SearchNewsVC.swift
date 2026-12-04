import UIKit

// Port of EasyJapaneseNews / EasyChineseNews SearchNewsVC
final class SearchNewsVC: UIViewController, UISearchBarDelegate, UITableViewDataSource, UITableViewDelegate {
    private let searchBar = UISearchBar()
    private let tableView = UITableView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var results: [News] = []
    private let track: TodaiiTrack

    init(track: TodaiiTrack) {
        self.track = track
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Search \(track.displayName) News"
        view.backgroundColor = MyThemes.shared.backgroundColor

        searchBar.delegate = self
        searchBar.placeholder = "Search keywords, topics, vocabulary..."
        searchBar.tintColor = track.tintColor
        searchBar.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(NewsCell.self, forCellReuseIdentifier: "NewsCell")
        tableView.translatesAutoresizingMaskIntoConstraints = false

        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(searchBar)
        view.addSubview(tableView)
        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),

            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        searchBar.becomeFirstResponder()
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        guard let kw = searchBar.text?.trimmingCharacters(in: .whitespacesAndNewlines), !kw.isEmpty else { return }
        spinner.startAnimating()
        Task {
            let fetched = (try? await TodaiiUnifiedAPIClient.shared.searchNews(track: track, keyword: kw)) ?? []
            let finalItems = fetched.isEmpty
                ? OfflineLookupCoordinator.shared.fallbackNews(for: track, isDifficult: false).filter {
                    $0.title.localizedCaseInsensitiveContains(kw) || $0.desc.localizedCaseInsensitiveContains(kw)
                }
                : fetched
            await MainActor.run {
                self.spinner.stopAnimating()
                self.results = finalItems
                self.tableView.reloadData()
                if finalItems.isEmpty {
                    NotificationBanner.show(title: "No articles found for '\(kw)'", in: self)
                }
            }
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { results.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "NewsCell", for: indexPath) as! NewsCell
        cell.configure(with: results[indexPath.row], track: track)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let detail = DetailNewsVC(news: results[indexPath.row], track: track)
        navigationController?.pushViewController(detail, animated: true)
    }
}
