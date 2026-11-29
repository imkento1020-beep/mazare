import CoreLocation
import Foundation

enum PostLocationFormatting {
    static func distanceKm(from user: CLLocationCoordinate2D, shop: Shop) -> String? {
        guard let lat = shop.latitude, let lng = shop.longitude else { return nil }
        let a = CLLocation(latitude: user.latitude, longitude: user.longitude)
        let b = CLLocation(latitude: lat, longitude: lng)
        let km = a.distance(from: b) / 1000
        guard km.isFinite else { return nil }
        return String(format: "%.1fkm", km)
    }

    /// Web `getPostCardLocationLabel` と同様「駅 · 0.3km」
    static func locationLabel(user: CLLocationCoordinate2D?, shop: Shop?) -> String? {
        guard let shop else { return nil }
        let station = shop.nearestStation?.trimmingCharacters(in: .whitespacesAndNewlines)
        let stationLabel = station.flatMap { $0.isEmpty ? nil : formatStation($0) }
        let distance = user.flatMap { distanceKm(from: $0, shop: shop) }

        if let stationLabel, let distance {
            return "\(stationLabel) · \(distance)"
        }
        if let stationLabel { return stationLabel }
        if let distance { return distance }
        return nil
    }

    private static func formatStation(_ raw: String) -> String {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasSuffix("駅") { return t }
        return "\(t)駅"
    }
}