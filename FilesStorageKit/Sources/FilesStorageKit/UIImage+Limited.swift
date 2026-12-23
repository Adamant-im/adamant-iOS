import ImageIO
import UIKit

extension UIImage {
    /// A small file can contain an image with billions of pixels. The system stops an app that tries to draw it.
    /// Big images are made smaller, and too big ones are not shown at all.
    static func limited(data: Data) -> UIImage? {
        guard
            let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, .zero, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Double,
            let height = properties[kCGImagePropertyPixelHeight] as? Double,
            width > .zero, height > .zero, width * height <= maxPixels
        else { return nil }

        guard max(width, height) > maxSide else { return UIImage(data: data) }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide
        ]

        return CGImageSourceCreateThumbnailAtIndex(source, .zero, options as CFDictionary).map { UIImage(cgImage: $0) }
    }
}

private let maxPixels: Double = 100_000_000
private let maxSide: Double = 3_000
