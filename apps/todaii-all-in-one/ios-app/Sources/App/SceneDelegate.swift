import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        let tabBar = MyTabBar()
        window.rootViewController = tabBar
        window.overrideUserInterfaceStyle = MyUserDefault.shared.hasExplicitNightModePreference
            ? (MyUserDefault.shared.isNightMode ? .dark : .light)
            : .unspecified
        window.tintColor = TodaiiTrackManager.shared.currentTrack.tintColor
        self.window = window
        window.makeKeyAndVisible()

        if !MyUserDefault.shared.hasSeenOnboarding {
            let onboarding = OnboardingVC()
            onboarding.modalPresentationStyle = .fullScreen
            tabBar.present(onboarding, animated: false)
        }
    }
}
