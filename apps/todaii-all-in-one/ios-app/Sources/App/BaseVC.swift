import UIKit

// Port of EasyJapaneseNews BaseVC & EasyChineseNews.BaseVC (0x1011653c0)
class BaseVC: UIViewController {
    let trackSwitcherButton = TrackSwitcherButton()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MyThemes.shared.backgroundColor

        NotificationCenter.default.addObserver(self, selector: #selector(handleTrackNotification(_:)), name: .todaiiTrackDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleThemeNotification), name: .todaiiThemeDidChange, object: nil)

        if navigationController?.viewControllers.first === self {
            trackSwitcherButton.onTap = { [weak self] in
                self?.presentTrackHub()
            }
            navigationItem.leftBarButtonItem = UIBarButtonItem(customView: trackSwitcherButton)
        }
        applyTheme()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleTrackNotification(_ note: Notification) {
        trackSwitcherButton.refreshAppearance()
        let track = TodaiiTrackManager.shared.currentTrack
        onTrackChanged(track)
        applyTheme()
    }

    @objc private func handleThemeNotification() {
        applyTheme()
    }

    func onTrackChanged(_ track: TodaiiTrack) {
        // Subclasses override to reload track-specific content
    }

    func applyTheme() {
        view.backgroundColor = MyThemes.shared.backgroundColor
        trackSwitcherButton.refreshAppearance()
    }

    func presentTrackHub() {
        let sheet = TrackHubSheetVC()
        let nav = UINavigationController(rootViewController: sheet)
        if let sc = nav.sheetPresentationController {
            sc.detents = [.medium(), .large()]
            sc.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }
}
