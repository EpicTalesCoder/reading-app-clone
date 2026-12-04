import ObjectiveC
import UIKit

// Native NSCache + URLSession replacement for SDWebImage
final class ImageCacheLoader {
    static let shared = ImageCacheLoader()
    private static var urlAssocKey: UInt8 = 0

    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 180
        c.totalCostLimit = 48 * 1024 * 1024
        return c
    }()

    private init() {}

    func load(urlString: String?, into imageView: UIImageView, placeholder: UIImage? = nil) {
        objc_setAssociatedObject(imageView, &Self.urlAssocKey, urlString, .OBJC_ASSOCIATION_COPY_NONATOMIC)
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
                guard let iv = imageView else { return }
                let active = objc_getAssociatedObject(iv, &Self.urlAssocKey) as? String
                if active == urlString {
                    iv.image = img
                }
            }
        }.resume()
    }
}
