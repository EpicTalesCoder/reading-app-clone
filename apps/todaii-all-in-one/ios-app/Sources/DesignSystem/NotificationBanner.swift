import UIKit

// Port of EasyJapaneseNews.BaseNotificationBanner
final class NotificationBanner {
    static func show(title: String, in viewController: UIViewController? = nil, isError: Bool = false) {
        DispatchQueue.main.async {
            let hostView: UIView?
            if let vc = viewController {
                hostView = vc.view
            } else {
                hostView = UIApplication.shared.connectedScenes
                    .compactMap { $0 as? UIWindowScene }
                    .flatMap { $0.windows }
                    .first(where: { $0.isKeyWindow })
            }
            guard let container = hostView else { return }

            let banner = UIView()
            banner.backgroundColor = isError ? UIColor.todaiiHex("#DC2626") : UIColor.todaiiHex("#1E293B")
            banner.layer.cornerRadius = 12
            banner.layer.shadowColor = UIColor.black.cgColor
            banner.layer.shadowOpacity = 0.18
            banner.layer.shadowOffset = CGSize(width: 0, height: 4)
            banner.layer.shadowRadius = 8
            banner.alpha = 0
            banner.translatesAutoresizingMaskIntoConstraints = false

            let label = UILabel()
            label.text = title
            label.textColor = .white
            label.font = .systemFont(ofSize: 13, weight: .semibold)
            label.numberOfLines = 2
            label.textAlignment = .center
            label.translatesAutoresizingMaskIntoConstraints = false
            banner.addSubview(label)
            container.addSubview(banner)

            NSLayoutConstraint.activate([
                label.topAnchor.constraint(equalTo: banner.topAnchor, constant: 10),
                label.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -10),
                label.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 14),
                label.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -14),

                banner.topAnchor.constraint(equalTo: container.safeAreaLayoutGuide.topAnchor, constant: 8),
                banner.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                banner.widthAnchor.constraint(lessThanOrEqualTo: container.widthAnchor, constant: -32)
            ])

            UIView.animate(withDuration: 0.25) {
                banner.alpha = 1
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                UIView.animate(withDuration: 0.25, animations: {
                    banner.alpha = 0
                }, completion: { _ in
                    banner.removeFromSuperview()
                })
            }
        }
    }
}
