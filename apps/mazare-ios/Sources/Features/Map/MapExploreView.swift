import MapKit
import SwiftUI

struct ShopMapPin: Identifiable {
    let id: String
    let name: String
    let count: Int
    let coordinate: CLLocationCoordinate2D
}

@MainActor
final class MapExploreViewModel: ObservableObject {
    @Published var pins: [ShopMapPin] = []
    @Published var activities: [MapShopActivity] = []
    @Published var selectedShopId: String?
    @Published var loading = false
    @Published var error: String?

    @Published var metric: MapActivityMetric = .posts
    @Published var window: MapActivityWindow = .h3

    @Published var cameraPosition: MapCameraPosition = .automatic

    private var posts: [VibePost] = []
    private var shops: [Shop] = []
    private var checkinCounts: [String: Int] = [:]

    func load() async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            async let postsTask = MapActivityRepository.shared.fetchMapPosts()
            async let shopsTask = ShopRepository.shared.fetchAll()
            async let checkinsTask = CheckinRepository.shared.fetchActiveCountsByShop()

            posts = try await postsTask
            shops = try await shopsTask
            checkinCounts = (try? await checkinsTask) ?? [:]
            rebuildActivities()
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }

    func setMetric(_ metric: MapActivityMetric) {
        self.metric = metric
        rebuildActivities()
    }

    func setWindow(_ window: MapActivityWindow) {
        self.window = window
        rebuildActivities()
    }

    func rebuildActivities() {
        switch metric {
        case .posts:
            activities = MapActivityLogic.buildFromPosts(posts, window: window)
        case .checkins:
            activities = MapActivityLogic.buildFromCheckins(shops: shops, counts: checkinCounts)
        }

        pins = activities.compactMap { item in
            guard let coord = item.shop.coordinate else { return nil }
            return ShopMapPin(
                id: item.shopId,
                name: item.shop.name,
                count: item.postCount,
                coordinate: .init(latitude: coord.lat, longitude: coord.lng)
            )
        }

        if let first = pins.first, case .automatic = cameraPosition {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: first.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
                )
            )
        }

        if let selectedShopId, !activities.contains(where: { $0.shopId == selectedShopId }) {
            self.selectedShopId = nil
        }
    }

    func centerOnUser(_ coordinate: CLLocationCoordinate2D?) {
        guard let coordinate else { return }
        cameraPosition = .region(
            MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
            )
        )
    }
}

struct MapExploreView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var model = MapExploreViewModel()
    @ObservedObject private var location = LocationService.shared

    var body: some View {
        NavigationStack {
            ZStack(alignment: .topLeading) {
                Map(position: $model.cameraPosition, selection: $model.selectedShopId) {
                    ForEach(model.pins) { pin in
                        Marker("\(pin.name) (\(pin.count))", coordinate: pin.coordinate)
                            .tag(pin.id)
                    }
                    UserAnnotation()
                }
                .mapStyle(.standard(elevation: .realistic))
                .ignoresSafeArea(edges: .bottom)

                VStack(alignment: .leading, spacing: 8) {
                    mapFilterCard(title: "地図の表示") {
                        HStack(spacing: 6) {
                            ForEach(MapActivityMetric.allCases) { metric in
                                filterChip(metric.label, active: model.metric == metric) {
                                    model.setMetric(metric)
                                }
                            }
                        }
                    }

                    if model.metric == .posts {
                        mapFilterCard(title: "投稿数の集計") {
                            HStack(spacing: 6) {
                                ForEach(MapActivityWindow.allCases) { window in
                                    filterChip(window.label, active: model.window == window) {
                                        model.setWindow(window)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)

                VStack {
                    HStack {
                        Spacer()
                        Button {
                            location.requestWhenInUse()
                            location.refresh()
                            model.centerOnUser(location.coordinate)
                        } label: {
                            Text("現在地")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(MazareTheme.foreground)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(MazareTheme.card.opacity(0.95))
                                .clipShape(Capsule())
                        }
                    }
                    Spacer()
                }
                .padding()
            }
            .navigationTitle("地図")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if appState.isRegisteredUser {
                    ToolbarItem(placement: .topBarTrailing) {
                        NotificationInboxToolbarButton()
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let shopId = model.selectedShopId,
                   let activity = model.activities.first(where: { $0.shopId == shopId }) {
                    NavigationLink {
                        ShopDetailView(shopId: shopId)
                    } label: {
                        HStack {
                            ShopRowCard(shop: activity.shop)
                            Spacer()
                            Text(model.metric == .checkins ? "チェックイン \(activity.postCount)人" : "投稿 \(activity.postCount)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(MazareTheme.accent)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                }
            }
            .overlay {
                if model.loading {
                    ProgressView("地図を読み込んでいます")
                        .padding()
                        .background(MazareTheme.card.opacity(0.9))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .task {
                location.requestWhenInUse()
                await model.load()
                if let coord = location.coordinate {
                    model.centerOnUser(coord)
                }
            }
        }
    }

    private func mapFilterCard(title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(MazareTheme.muted)
                .padding(.horizontal, 4)
            content()
        }
        .padding(8)
        .background(MazareTheme.card.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.1)))
    }

    private func filterChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(active ? MazareTheme.accent : Color.clear)
                .foregroundStyle(active ? Color.white : MazareTheme.muted)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}