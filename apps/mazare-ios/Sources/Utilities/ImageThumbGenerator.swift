import UIKit
import AVFoundation

enum ImageThumbGenerator {
    private static let maxEdge: CGFloat = 480
    private static let jpegQuality: CGFloat = 0.78

    static func jpegThumbData(from imageData: Data) -> Data? {
        guard let image = UIImage(data: imageData) else { return nil }
        return jpegThumbData(from: image)
    }

    static func jpegThumbData(from image: UIImage) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, maxEdge / max(size.width, size.height))
        let target = CGSize(
            width: max(1, floor(size.width * scale)),
            height: max(1, floor(size.height * scale))
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return rendered.jpegData(compressionQuality: jpegQuality)
    }

    static func posterUIImage(fromVideoURL url: URL) async -> UIImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxEdge, height: maxEdge)
        let time = CMTime(seconds: 0.08, preferredTimescale: 600)

        return await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { cgImage, _, error in
                guard let cgImage, error == nil else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: UIImage(cgImage: cgImage))
            }
        }
    }

    static func videoPosterData(from videoData: Data) async -> Data? {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("mazare-poster-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: temp) }
        do {
            try videoData.write(to: temp)
        } catch {
            return nil
        }

        let asset = AVURLAsset(url: temp)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxEdge, height: maxEdge)
        let time = CMTime(seconds: 0.08, preferredTimescale: 600)

        return await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { cgImage, _, error in
                guard let cgImage, error == nil else {
                    continuation.resume(returning: nil)
                    return
                }
                let uiImage = UIImage(cgImage: cgImage)
                continuation.resume(returning: jpegThumbData(from: uiImage))
            }
        }
    }
}