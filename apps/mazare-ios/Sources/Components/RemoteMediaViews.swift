import AVFoundation
import SwiftUI

enum VideoPosterDisplayCache {
    private static let cache = NSCache<NSString, UIImage>()

    static func image(forKey key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    static func store(_ image: UIImage, forKey key: String) {
        cache.setObject(image, forKey: key as NSString)
    }
}

enum RemoteImageLoader {
    static func loadFirst(from urls: [URL]) async -> UIImage? {
        for url in urls {
            if let image = await load(from: url, fallback: nil) {
                return image
            }
        }
        return nil
    }

    static func load(from url: URL, fallback: URL? = nil) async -> UIImage? {
        var request = URLRequest(url: url)
        request.cachePolicy = .returnCacheDataElseLoad
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200 ... 299).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            if let image = UIImage(data: data) {
                return image
            }
            throw URLError(.cannotDecodeContentData)
        } catch {
            guard let fallback, fallback != url else { return nil }
            return await load(from: fallback, fallback: nil)
        }
    }
}

/// 保存ポスターが無い動画向け: リモート動画から 1 フレームを生成（メモリキャッシュ）
struct RemoteVideoFrameFillImage: View {
    let videoURL: URL
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if failed {
                MazareTheme.card
            } else {
                ProgressView().tint(MazareTheme.accent)
            }
        }
        .task(id: videoURL) {
            failed = false
            image = nil
            let key = videoURL.absoluteString
            if let cached = VideoPosterDisplayCache.image(forKey: key) {
                image = cached
                return
            }
            if let generated = await ImageThumbGenerator.posterUIImage(fromVideoURL: videoURL) {
                VideoPosterDisplayCache.store(generated, forKey: key)
                image = generated
            } else {
                failed = true
            }
        }
    }
}

struct RemoteFillImage: View {
    let url: URL
    var fallbackURL: URL?
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if failed {
                MazareTheme.card
            } else {
                ProgressView().tint(MazareTheme.accent)
            }
        }
        .task(id: url) {
            failed = false
            image = nil
            if let loaded = await RemoteImageLoader.load(from: url, fallback: fallbackURL) {
                image = loaded
            } else {
                failed = true
            }
        }
    }
}

struct LoopingPostVideoView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> LoopingPlayerUIView {
        LoopingPlayerUIView()
    }

    func updateUIView(_ uiView: LoopingPlayerUIView, context: Context) {
        uiView.setURL(url)
    }

    static func dismantleUIView(_ uiView: LoopingPlayerUIView, coordinator: ()) {
        uiView.teardown()
    }
}

final class LoopingPlayerUIView: UIView {
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var currentURL: URL?

    override class var layerClass: AnyClass { AVPlayerLayer.self }

    private var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }

    func setURL(_ url: URL) {
        guard currentURL != url else {
            player?.play()
            return
        }
        teardown()
        currentURL = url

        let item = AVPlayerItem(url: url)
        let queue = AVQueuePlayer(playerItem: item)
        queue.isMuted = true
        looper = AVPlayerLooper(player: queue, templateItem: item)
        player = queue
        playerLayer.player = queue
        playerLayer.videoGravity = .resizeAspectFill
        queue.play()
    }

    func teardown() {
        player?.pause()
        playerLayer.player = nil
        looper = nil
        player = nil
        currentURL = nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
    }
}