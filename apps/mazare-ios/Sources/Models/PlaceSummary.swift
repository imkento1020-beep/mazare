import Foundation

struct PlaceSummary: Codable, Identifiable, Hashable {
    let googlePlaceId: String
    let name: String
    let address: String
    let latitude: Double
    let longitude: Double
    let types: [String]
    let openHoursText: String?
    let photoUrl: String?
    let shopId: String?

    var id: String { shopId ?? googlePlaceId }

    enum CodingKeys: String, CodingKey {
        case googlePlaceId, name, address, latitude, longitude, types, shopId
        case openHoursText
        case photoUrl
    }
}