import UIKit
import WebKit

// Port of EasyJapaneseNews.VideosVC (0x23c7950), EasyChineseNews.VideoVC (0x10116d568) & PodcastVC (0x101184310)
final class MediaHubVC: BaseVC, UITableViewDataSource, UITableViewDelegate {
    private let segment = UISegmentedControl(items: ["Bilingual Videos", "Podcasts RSS"])
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    private var videos: [Song] = []
    private var selectedChannelIdx = 0
    private var episodes: [PodcastEpisode] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadContent()
    }

    override func onTrackChanged(_ track: TodaiiTrack) {
        selectedChannelIdx = 0
        updateTitle(track)
        loadContent()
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

    private func updateTitle(_ track: TodaiiTrack) {
        navigationItem.title = "\(track.displayName) Media"
    }

    private func setupUI() {
        updateTitle(TodaiiTrackManager.shared.currentTrack)
        segment.selectedSegmentIndex = 0
        segment.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segment.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(segment)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            segment.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            segment.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            segment.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),

            tableView.topAnchor.constraint(equalTo: segment.bottomAnchor, constant: 6),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
    }

    @objc private func segmentChanged() { loadContent() }

    private func loadContent() {
        let track = TodaiiTrackManager.shared.currentTrack
        updateTitle(track)
        if segment.selectedSegmentIndex == 0 {
            Task {
                let fetched = (try? await TodaiiUnifiedAPIClient.shared.fetchVideos(track: track)) ?? []
                await MainActor.run {
                    self.videos = fetched.isEmpty
                        ? [Song(id: 1, title: "\(track.displayName) Daily News Listening", youtubeId: "dQw4w9WgXcQ", duration: "04:15")]
                        : fetched
                    self.tableView.reloadData()
                }
            }
        } else {
            let channels = track.podcastChannels
            guard selectedChannelIdx < channels.count else { return }
            let url = channels[selectedChannelIdx].feedURL
            Task {
                let eps = (try? await TodaiiUnifiedAPIClient.shared.fetchPodcastEpisodes(rssURL: url)) ?? []
                await MainActor.run {
                    self.episodes = eps
                    self.tableView.reloadData()
                }
            }
        }
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        segment.selectedSegmentIndex == 0 ? 1 : 2
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if segment.selectedSegmentIndex == 0 {
            return "Pikasmart Bilingual Videos (\(TodaiiTrackManager.shared.currentTrack.displayName))"
        }
        return section == 0 ? "Podcast Channels" : "Episodes"
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let track = TodaiiTrackManager.shared.currentTrack
        if segment.selectedSegmentIndex == 0 { return videos.count }
        if section == 0 { return track.podcastChannels.count }
        return max(1, episodes.count)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let track = TodaiiTrackManager.shared.currentTrack
        let cell = tableView.dequeueReusableCell(withIdentifier: "MediaCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "MediaCell")
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.textLabel?.textColor = MyThemes.shared.textColor
        cell.detailTextLabel?.textColor = MyThemes.shared.subtextColor
        cell.accessoryType = .none

        if segment.selectedSegmentIndex == 0 {
            let v = videos[indexPath.row]
            cell.textLabel?.text = v.title
            cell.detailTextLabel?.text = v.duration ?? "Bilingual Transcript"
            cell.accessoryType = .disclosureIndicator
        } else if indexPath.section == 0 {
            let ch = track.podcastChannels[indexPath.row]
            cell.textLabel?.text = ch.title
            cell.detailTextLabel?.text = ch.subtitle
            cell.accessoryType = (indexPath.row == selectedChannelIdx) ? .checkmark : .none
            cell.tintColor = track.tintColor
        } else if episodes.isEmpty {
            cell.textLabel?.text = "Tap a channel above or connect to fetch RSS episodes"
            cell.detailTextLabel?.text = nil
        } else {
            let ep = episodes[indexPath.row]
            cell.textLabel?.text = ep.title
            cell.detailTextLabel?.text = ep.duration.isEmpty ? ep.summary : "\(ep.duration) · \(ep.summary)"
            cell.accessoryType = .disclosureIndicator
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let track = TodaiiTrackManager.shared.currentTrack
        if segment.selectedSegmentIndex == 0 {
            let v = videos[indexPath.row]
            navigationController?.pushViewController(VideoDetailPlayerVC(song: v, track: track), animated: true)
        } else if indexPath.section == 0 {
            selectedChannelIdx = indexPath.row
            loadContent()
        } else if !episodes.isEmpty {
            let ep = episodes[indexPath.row]
            AudioHelper.shared.playAudioURL(ep.link, fallbackText: ep.title + ". " + ep.summary, track: track)
            NotificationBanner.show(title: "Playing: \(ep.title)", in: self)
        }
    }
}

private final class VideoDetailPlayerVC: UIViewController, UITableViewDataSource {
    private let webView = WKWebView()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var sentences: [SongSentenceItem] = []
    private let song: Song
    private let track: TodaiiTrack

    init(song: Song, track: TodaiiTrack) {
        self.song = song
        self.track = track
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = song.title
        view.backgroundColor = MyThemes.shared.backgroundColor

        webView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(webView)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            webView.heightAnchor.constraint(equalToConstant: 210),

            tableView.topAnchor.constraint(equalTo: webView.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        if let yt = song.youtubeId, !yt.isEmpty {
            let html = "<body style='margin:0;background:#000'><iframe width='100%' height='100%' src='https://www.youtube.com/embed/\(yt)' frameborder='0' allowfullscreen></iframe></body>"
            webView.loadHTMLString(html, baseURL: nil)
        }

        Task {
            let items = (try? await TodaiiUnifiedAPIClient.shared.fetchVideoSentences(songId: song.id)) ?? []
            await MainActor.run {
                self.sentences = items.isEmpty
                    ? [SongSentenceItem(text: song.title, mean: "Bilingual subtitles load when connected.")]
                    : items
                self.tableView.reloadData()
            }
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { sentences.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "LyricCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "LyricCell")
        let s = sentences[indexPath.row]
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.textLabel?.text = s.text
        cell.textLabel?.textColor = MyThemes.shared.textColor
        cell.textLabel?.numberOfLines = 0
        cell.detailTextLabel?.text = s.mean
        cell.detailTextLabel?.textColor = MyThemes.shared.subtextColor
        cell.detailTextLabel?.numberOfLines = 0
        return cell
    }
}
