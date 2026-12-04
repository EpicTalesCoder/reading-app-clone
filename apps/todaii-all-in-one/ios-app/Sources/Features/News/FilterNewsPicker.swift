import UIKit

// Port of Topic & Source filter sheet across all 4 Todaii apps
final class FilterNewsPicker: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let topics = ["All", "World", "Society", "Economy", "Technology", "Science", "Culture", "Education", "Sport", "Life"]
    private let track: TodaiiTrack
    private let selectedTopic: String
    private let onSelect: (String) -> Void

    init(track: TodaiiTrack, selectedTopic: String, onSelect: @escaping (String) -> Void) {
        self.track = track
        self.selectedTopic = selectedTopic
        self.onSelect = onSelect
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "\(track.displayName) Topics"
        view.backgroundColor = MyThemes.shared.backgroundColor
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .close, target: self, action: #selector(closeTapped))
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        view.addSubview(tableView)
        tableView.pinEdges(to: view.safeAreaLayoutGuide)
    }

    @objc private func closeTapped() { dismiss(animated: true) }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { topics.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "TopicCell") ?? UITableViewCell(style: .default, reuseIdentifier: "TopicCell")
        let t = topics[indexPath.row]
        cell.textLabel?.text = t
        cell.textLabel?.textColor = MyThemes.shared.textColor
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.accessoryType = (t == selectedTopic) ? .checkmark : .none
        cell.tintColor = track.tintColor
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        onSelect(topics[indexPath.row])
        dismiss(animated: true)
    }
}
