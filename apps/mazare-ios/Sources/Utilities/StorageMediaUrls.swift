import Foundation

enum StorageMediaUrls {
    static func imageThumbURL(fullURLString: String) -> URL? {
        let thumb = deriveImageThumbPath(fullURLString)
        return URL(string: thumb)
    }

    static func videoPosterURL(videoURLString: String) -> URL? {
        let poster = deriveVideoPosterPath(videoURLString)
        return URL(string: poster)
    }

    static func deriveImageThumbPath(_ full: String) -> String {
        if full.contains("-thumb.") { return full }
        if let range = full.range(of: ".", options: .backwards) {
            return String(full[..<range.lowerBound]) + "-thumb.jpg"
        }
        return full + "-thumb.jpg"
    }

    static func deriveVideoPosterPath(_ full: String) -> String {
        if full.contains("-poster.") { return full }
        let lower = full.lowercased()
        if lower.contains("-video.mp4") {
            return full.replacingOccurrences(of: "-video.mp4", with: "-video-poster.jpg", options: .caseInsensitive)
        }
        if lower.contains("-video.mov") {
            return full.replacingOccurrences(of: "-video.mov", with: "-video-poster.jpg", options: .caseInsensitive)
        }
        if let range = full.range(of: ".", options: .backwards) {
            return String(full[..<range.lowerBound]) + "-poster.jpg"
        }
        return full + "-poster.jpg"
    }

    static func thumbStoragePath(forOriginalPath path: String) -> String {
        if let dot = path.lastIndex(of: ".") {
            return String(path[..<dot]) + "-thumb.jpg"
        }
        return path + "-thumb.jpg"
    }

    static func videoPosterStoragePath(forOriginalPath path: String) -> String {
        let lower = path.lowercased()
        if lower.hasSuffix("-video.mov") {
            return String(path.dropLast("-video.mov".count)) + "-video-poster.jpg"
        }
        if lower.hasSuffix("-video.mp4") {
            return String(path.dropLast("-video.mp4".count)) + "-video-poster.jpg"
        }
        if let dot = path.lastIndex(of: ".") {
            return String(path[..<dot]) + "-poster.jpg"
        }
        return path + "-poster.jpg"
    }
}