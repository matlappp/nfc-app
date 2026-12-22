import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Shrinks photos for posts and decodes them for display, off the main thread.
nonisolated enum PhotoProcessing {
    /// The longest side of a saved photo, in pixels.
    static let savedPixelSize = 1600

    /// A JPEG no larger than `savedPixelSize`, turned upright. Nil when `data` isn't an image.
    @concurrent
    static func preparedJPEG(from data: Data) async -> Data? {
        guard let image = thumbnail(from: data, maxPixelSize: savedPixelSize) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    /// The image in `data`, scaled down to `maxPixelSize` and turned upright.
    @concurrent
    static func image(from data: Data, maxPixelSize: Int) async -> CGImage? {
        thumbnail(from: data, maxPixelSize: maxPixelSize)
    }

    private static func thumbnail(from data: Data, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
