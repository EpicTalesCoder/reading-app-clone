import UIKit

// Port of EasyJapaneseNews.AccountVC / ProfileAnalysticViewModel (0x243b658) & ProfileVC across CN/KR/EN
final class ProfileHubVC: BaseVC, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = "Library & Profile"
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

    func numberOfSections(in tableView: UITableView) -> Int { 4 }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "Study Progress (Unified 4-in-1)"
        case 1: return "Tools & Practice"
        case 2: return "Display, Audio & Voice"
        default: return "Account & Build Info"
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return 5
        case 1: return 3
        case 2: return 5
        default: return 2
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ProfCell") ?? UITableViewCell(style: .value1, reuseIdentifier: "ProfCell")
        cell.backgroundColor = MyThemes.shared.cardBackgroundColor
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        cell.textLabel?.textColor = MyThemes.shared.textColor
        cell.textLabel?.numberOfLines = 1
        cell.textLabel?.lineBreakMode = .byTruncatingTail
        cell.detailTextLabel?.font = .systemFont(ofSize: 13, weight: .regular)
        cell.detailTextLabel?.textColor = MyThemes.shared.subtextColor
        cell.detailTextLabel?.numberOfLines = 1
        cell.detailTextLabel?.lineBreakMode = .byTruncatingTail
        cell.accessoryView = nil
        cell.accessoryType = .none

        let track = TodaiiTrackManager.shared.currentTrack
        switch (indexPath.section, indexPath.row) {
        case (0, 0):
            let total = Storage.shared.summaryCounts()
            cell.textLabel?.text = "🔥 Streak: \(MyUserDefault.shared.streakCount)d"
            cell.detailTextLabel?.text = "\(total.read) read · \(total.words) words"
        case (0, 1...4):
            let t = TodaiiTrack.allCases[indexPath.row - 1]
            let s = Storage.shared.summaryCounts(for: t)
            cell.textLabel?.text = "\(t.flagEmoji) \(t.displayName)"
            cell.detailTextLabel?.text = "\(s.read) read · \(s.words) words"
            cell.accessoryType = (t == track) ? .checkmark : .none
            cell.tintColor = t.tintColor
        case (1, 0):
            cell.textLabel?.text = "Vocabulary Notebooks"
            cell.detailTextLabel?.text = "\(Storage.shared.savedWords(for: nil).count)"
            cell.accessoryType = .disclosureIndicator
        case (1, 1):
            cell.textLabel?.text = "My Reading"
            cell.detailTextLabel?.text = track.displayName
            cell.accessoryType = .disclosureIndicator
        case (1, 2):
            cell.textLabel?.text = "Switch Track"
            cell.detailTextLabel?.text = "\(track.flagEmoji) \(track.displayName)"
            cell.accessoryType = .disclosureIndicator
        case (2, 0):
            cell.textLabel?.text = "OLED Night Mode"
            let sw = UISwitch()
            sw.isOn = MyThemes.shared.isDark(for: traitCollection)
            sw.addTarget(self, action: #selector(toggleNight(_:)), for: .valueChanged)
            cell.accessoryView = sw
            cell.detailTextLabel?.text = nil
        case (2, 1):
            cell.textLabel?.text = "Font Size"
            cell.detailTextLabel?.text = "\(Int(MyUserDefault.shared.fontSize)) pt"
            cell.accessoryType = .disclosureIndicator
        case (2, 2):
            cell.textLabel?.text = "Translate Language"
            cell.detailTextLabel?.text = MyUserDefault.shared.userLanguage.uppercased()
            cell.accessoryType = .disclosureIndicator
        case (2, 3):
            cell.textLabel?.text = "English Accent"
            cell.detailTextLabel?.text = MyUserDefault.shared.englishVoiceAccent.uppercased()
            cell.accessoryType = .disclosureIndicator
        case (2, 4):
            cell.textLabel?.text = "Playback Speed"
            cell.detailTextLabel?.text = String(format: "%.2gx", MyUserDefault.shared.audioRate)
            cell.accessoryType = .disclosureIndicator
        case (3, 0):
            if let email = MyUserDefault.shared.accountEmail {
                cell.textLabel?.text = "Signed In (\(email))"
                cell.detailTextLabel?.text = "Sign Out"
            } else {
                cell.textLabel?.text = "Sign In (Todaii)"
                cell.detailTextLabel?.text = "Guest"
            }
            cell.accessoryType = .disclosureIndicator
        default:
            let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "4.5.8"
            let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "565"
            cell.textLabel?.text = "Todaii All-in-One"
            cell.detailTextLabel?.text = "v\(v) (\(b))"
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let track = TodaiiTrackManager.shared.currentTrack

        switch (indexPath.section, indexPath.row) {
        case (0, 1...4):
            let chosen = TodaiiTrack.allCases[indexPath.row - 1]
            TodaiiTrackManager.shared.currentTrack = chosen
            MyThemes.shared.applyWindowInterfaceStyle()
            NotificationBanner.show(title: "Switched to \(chosen.flagEmoji) \(chosen.displayName)", in: self)
        case (1, 0):
            navigationController?.pushViewController(NotebookVC(), animated: true)
        case (1, 1):
            navigationController?.pushViewController(MyReadingVC(track: track), animated: true)
        case (1, 2):
            presentTrackHub()
        case (2, 1):
            let vc = DetailSettingsView(track: track)
            vc.onSettingsUpdated = { [weak self] in self?.tableView.reloadData() }
            present(UINavigationController(rootViewController: vc), animated: true)
        case (2, 2):
            let langs = ["vi", "en", "ja", "zh-CN", "ko"]
            let cur = MyUserDefault.shared.userLanguage
            let idx = langs.firstIndex(of: cur) ?? 0
            MyUserDefault.shared.userLanguage = langs[(idx + 1) % langs.count]
            tableView.reloadData()
        case (2, 3):
            MyUserDefault.shared.englishVoiceAccent = (MyUserDefault.shared.englishVoiceAccent == "uk") ? "us" : "uk"
            tableView.reloadData()
        case (2, 4):
            let rates: [Float] = [0.75, 1.0, 1.15, 1.35]
            let cur = MyUserDefault.shared.audioRate
            let next = rates.first(where: { $0 > cur + 0.02 }) ?? rates[0]
            AudioHelper.shared.setPlaybackRate(next)
            tableView.reloadData()
        case (3, 0):
            handleAuthTap(track: track)
        default:
            break
        }
    }

    @objc private func toggleNight(_ sender: UISwitch) {
        MyUserDefault.shared.isNightMode = sender.isOn
        MyThemes.shared.applyWindowInterfaceStyle()
        tableView.reloadData()
    }

    private func handleAuthTap(track: TodaiiTrack) {
        if MyUserDefault.shared.accountEmail != nil {
            MyUserDefault.shared.accountEmail = nil
            MyUserDefault.shared.accountToken = nil
            tableView.reloadData()
            return
        }
        let alert = UIAlertController(title: "Todaii Account Sign In", message: "Authenticate via \(track.displayName) REST API", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Email"; $0.keyboardType = .emailAddress }
        alert.addTextField { $0.placeholder = "Password"; $0.isSecureTextEntry = true }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign In", style: .default) { [weak self] _ in
            let email = alert.textFields?[0].text ?? ""
            let pass = alert.textFields?[1].text ?? ""
            Task {
                if let res = try? await TodaiiUnifiedAPIClient.shared.login(track: track, email: email, password: pass),
                   let token = res.token, !token.isEmpty {
                    await MainActor.run {
                        MyUserDefault.shared.accountEmail = email
                        MyUserDefault.shared.accountToken = token
                        self?.tableView.reloadData()
                        NotificationBanner.show(title: "Signed in cleanly", in: self)
                    }
                } else {
                    await MainActor.run {
                        NotificationBanner.show(title: "Login failed or offline", in: self, isError: true)
                    }
                }
            }
        })
        present(alert, animated: true)
    }
}
