import UIKit

// Native NSCache + URLSession replacement for SDWebImage
final class ImageCacheLoader {
    static let shared = ImageCacheLoader()

    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 180
        c.totalCostLimit = 48 * 1024 * 1024
        return c
    }()

    private init() {}

    func load(urlString: String?, into imageView: UIImageView, placeholder: UIImage? = nil) {
        imageView.image = placeholder
        guard let urlString = urlString, !urlString.isEmpty, let url = URL(string: urlString) else {
            return
        }
        let key = urlString as NSString
        if let cached = cache.object(forKey: key) {
            imageView.image = cached
            return
        }
        URLSession.shared.dataTask(with: url) { [weak self, weak imageView] data, _, _ in
            guard let data = data, let img = UIImage(data: data) else { return }
            self?.cache.setObject(img, forKey: key, cost: data.count)
            DispatchQueue.main.async {
                imageView?.image = img
            }
        }.resume()
    }
}
