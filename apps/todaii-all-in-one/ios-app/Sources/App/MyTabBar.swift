import UIKit

// Port of EasyJapaneseNews.MyTabBar (0x23cbcb8) & EasyChineseNews.MyTabBar (0x101172b08)
final class MyTabBar: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()
        setupTabs()
        updateTabAppearance()
        NotificationCenter.default.addObserver(self, selector: #selector(refreshAppearance), name: .todaiiTrackDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshAppearance), name: .todaiiThemeDidChange, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func setupTabs() {
        let newsVC = BaseNewsVC()
        let mediaVC = MediaHubVC()
        let examVC = ExamHubVC()
        let dictVC = DictHubVC()
        let profileVC = ProfileHubVC()

        let items: [(UIViewController, String, String, String)] = [
            (newsVC, "News", "newspaper", "newspaper.fill"),
            (mediaVC, "Media", "play.rectangle", "play.rectangle.fill"),
            (examVC, "Exams", "checkmark.seal", "checkmark.seal.fill"),
            (dictVC, "Dictionary", "character.book.closed", "character.book.closed.fill"),
            (profileVC, "Library", "person.crop.circle", "person.crop.circle.fill")
        ]

        viewControllers = items.enumerated().map { idx, tuple in
            let nav = UINavigationController(rootViewController: tuple.0)
            nav.navigationBar.prefersLargeTitles = false
            nav.tabBarItem = UITabBarItem(
                title: tuple.1,
                image: UIImage(systemName: tuple.2),
                selectedImage: UIImage(systemName: tuple.3)
            )
            nav.tabBarItem.tag = idx
            return nav
        }
    }

    @objc private func refreshAppearance() {
        updateTabAppearance()
    }

    private func updateTabAppearance() {
        let track = TodaiiTrackManager.shared.currentTrack
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundColor = MyThemes.shared.cardBackgroundColor
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.tintColor = track.tintColor

        let navApp = UINavigationBarAppearance()
        navApp.configureWithDefaultBackground()
        navApp.backgroundColor = MyThemes.shared.cardBackgroundColor
        navApp.titleTextAttributes = [.foregroundColor: MyThemes.shared.textColor]
        UINavigationBar.appearance().standardAppearance = navApp
        UINavigationBar.appearance().scrollEdgeAppearance = navApp
        for vc in viewControllers ?? [] {
            if let nav = vc as? UINavigationController {
                nav.navigationBar.standardAppearance = navApp
                nav.navigationBar.scrollEdgeAppearance = navApp
                nav.navigationBar.tintColor = track.tintColor
            }
        }

        if let examNav = viewControllers?[2] {
            switch track {
            case .japanese: examNav.tabBarItem.title = "JLPT"
            case .chinese: examNav.tabBarItem.title = "HSK"
            case .korean: examNav.tabBarItem.title = "TOPIK"
            case .english: examNav.tabBarItem.title = "Exams"
            }
        }
    }
}
