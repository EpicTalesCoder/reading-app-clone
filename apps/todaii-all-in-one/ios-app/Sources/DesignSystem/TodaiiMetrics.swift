import UIKit

// Evidence: iPhone XS Max hardware target spec (414x896 pt @3x, Notch 44 pt top / 34 pt bottom, 60 Hz OLED)
enum TodaiiMetrics {
    static let xsMaxWidth: CGFloat = 414
    static let xsMaxHeight: CGFloat = 896
    static let scaleFactor: CGFloat = 3
    static let portraitTopSafeArea: CGFloat = 44
    static let portraitBottomSafeArea: CGFloat = 34
    static let landscapeSideSafeArea: CGFloat = 44
    static let landscapeBottomSafeArea: CGFloat = 21

    static let horizontalPadding: CGFloat = 16
    static let cardCornerRadius: CGFloat = 14
    static let smallCornerRadius: CGFloat = 10
    static let pillCornerRadius: CGFloat = 16
    static let newsThumbSize: CGSize = CGSize(width: 108, height: 76)
    static let minTapTarget: CGFloat = 44
}

extension UIView {
    func pinEdges(to target: UILayoutGuide, insets: UIEdgeInsets = .zero) {
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: target.topAnchor, constant: insets.top),
            leadingAnchor.constraint(equalTo: target.leadingAnchor, constant: insets.left),
            trailingAnchor.constraint(equalTo: target.trailingAnchor, constant: -insets.right),
            bottomAnchor.constraint(equalTo: target.bottomAnchor, constant: -insets.bottom)
        ])
    }

    func pinEdges(to view: UIView, insets: UIEdgeInsets = .zero) {
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: view.topAnchor, constant: insets.top),
            leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: insets.left),
            trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -insets.right),
            bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -insets.bottom)
        ])
    }
}
