import Foundation

struct Shop: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let address: String?
    let genre: GenreValue?
    let openHours: String?
    let nearestStation: String?
    let cachedPhotoURL: String?
    let coverImage: String?
    let latitude: Double?
    let longitude: Double?
    let description: String?

    enum CodingKeys: String, CodingKey {
        case id, name, address, genre
        case openHours = "open_hours"
        case nearestStation = "nearest_station"
        case cachedPhotoURL = "cached_photo_url"
        case coverImage = "cover_image"
        case latitude, longitude, description
    }

    var photoURL: URL? {
        for raw in [cachedPhotoURL, coverImage].compactMap({ $0 }) {
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard t.hasPrefix("http"), let url = URL(string: t) else { continue }
            return url
        }
        return nil
    }

    var coordinate: (lat: Double, lng: Double)? {
        guard let latitude, let longitude else { return nil }
        return (latitude, longitude)
    }
}

enum GenreValue: Codable, Hashable {
    case string(String)
    case strings([String])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let s = try? container.decode(String.self) {
            self = .string(s)
        } else if let a = try? container.decode([String].self) {
            self = .strings(a)
        } else {
            self = .string("")
        }
    }

    var display: String {
        switch self {
        case .string(let s): return s
        case .strings(let arr): return arr.joined(separator: " · ")
        }
    }
}