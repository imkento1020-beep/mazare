import AVKit
import CoreLocation
import PhotosUI
import SwiftUI

@MainActor
final class GuestPostViewModel: ObservableObject {
    @Published var step: PostComposeStep = .shopSearch
    @Published var places: [PlaceSummary] = []
    @Published var shopQuery = ""
    @Published var selectedShopId: String?
    @Published var selectedPlace: PlaceSummary?
    @Published var loadingPlaces = false
    @Published var locationDenied = false
    @Published var checkinShop: (shopId: String, name: String)?

    @Published var imageItems: [PhotosPickerItem] = []
    @Published var imageDatas: [Data] = []
    @Published var imagePreviews: [UIImage] = []
    @Published var videoItem: PhotosPickerItem?
    @Published var videoData: Data?
    @Published var videoPlayer: AVPlayer?

    @Published var bodyText = ""
    @Published var mazaruSettings = PostMazaruSettings.initial()
    @Published var partySize: Int?
    @Published var postAudience: PostAudience = .network

    @Published var submitting = false
    @Published var message: String?
    @Published var error: String?

    var selectedShopName: String? {
        if let place = selectedPlace { return place.name }
        return places.first(where: { $0.shopId == selectedShopId })?.name
    }

    var canAdvance: Bool {
        switch step {
        case .shopSearch:
            return true
        case .shopPick:
            return selectedShopId != nil
        case .media:
            return !imageDatas.isEmpty || videoData != nil
        case .comment, .merge, .party, .audience, .preview:
            return true
        }
    }

    func goBack() {
        guard let prev = PostComposeStep(rawValue: step.rawValue - 1) else { return }
        step = prev
        error = nil
    }

    func goNext() {
        guard let next = PostComposeStep(rawValue: step.rawValue + 1) else { return }
        step = next
        error = nil
    }

    func selectPlace(_ place: PlaceSummary) {
        guard let shopId = place.shopId else {
            error = "この店はまだ準備中 → 別の店を選んでね"
            return
        }
        selectedShopId = shopId
        selectedPlace = place
        error = nil
    }

    func loadNearby(location: LocationService) async {
        loadingPlaces = true
        error = nil
        locationDenied = false
        defer { loadingPlaces = false }

        location.requestWhenInUse()
        location.refresh()
        guard let coord = location.coordinate else {
            locationDenied = true
            return
        }

        do {
            let found = try await PlacesAPIClient.shared.fetchNearby(
                latitude: coord.latitude,
                longitude: coord.longitude
            )
            places = found
            step = .shopPick
        } catch {
            if let placesError = error as? PlacesAPIError, case .empty = placesError {
                self.error = placesError.localizedDescription
                places = []
            } else {
                self.error = error.localizedDescription
            }
            step = .shopPick
        }
    }

    func searchPlaces() async {
        let query = shopQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            error = "2文字以上で検索してね"
            return
        }

        loadingPlaces = true
        error = nil
        defer { loadingPlaces = false }

        do {
            let found = try await PlacesAPIClient.shared.searchPlaces(query: query)
            places = found
            if found.isEmpty {
                error = "見つからない → 店名でもう一度検索してね"
            } else {
                step = .shopPick
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func useCheckinShop() {
        guard let checkin = checkinShop else { return }
        selectedShopId = checkin.shopId
        selectedPlace = PlaceSummary(
            googlePlaceId: "checkin-\(checkin.shopId)",
            name: checkin.name,
            address: "",
            latitude: 0,
            longitude: 0,
            types: [],
            openHoursText: nil,
            photoUrl: nil,
            shopId: checkin.shopId
        )
        if !places.contains(where: { $0.shopId == checkin.shopId }) {
            places.insert(selectedPlace!, at: 0)
        }
    }

    func loadImages() async {
        var datas: [Data] = []
        var previews: [UIImage] = []
        for item in imageItems.prefix(3) {
            if let data = try? await item.loadTransferable(type: Data.self) {
                datas.append(data)
                if let image = UIImage(data: data) {
                    previews.append(image)
                }
            }
        }
        if !datas.isEmpty {
            clearVideo()
            imageDatas = datas
            imagePreviews = previews
        }
    }

    func loadVideo() async {
        guard let videoItem else {
            clearVideo()
            return
        }
        if let data = try? await videoItem.loadTransferable(type: Data.self) {
            clearImages()
            videoData = data
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("compose-preview-\(UUID().uuidString).mov")
            try? data.write(to: tempURL)
            videoPlayer = AVPlayer(url: tempURL)
        }
    }

    func clearImages() {
        imageItems = []
        imageDatas = []
        imagePreviews = []
    }

    func clearVideo() {
        videoItem = nil
        videoData = nil
        videoPlayer = nil
    }

    func submit(userId: String?) async {
        guard let userId else {
            error = "ログインしてから投稿しよう"
            return
        }
        guard let shopId = selectedShopId else {
            error = "お店を選んでね"
            return
        }

        submitting = true
        error = nil
        message = nil
        defer { submitting = false }

        let parsed = parseBody(bodyText)
        var mazaru = mazaruSettings
        if mazaru.mode == "mazaru", mazaru.details.currentHeadcount == nil, let partySize {
            mazaru.details.currentHeadcount = partySize
        }

        do {
            let draft = GuestPostDraft(
                shopId: shopId,
                comment: parsed.comment,
                hashtags: parsed.hashtags,
                imageDatas: imageDatas,
                videoData: videoData,
                mazaruMode: mazaru.mode,
                mazaruDetails: mazaru.mode == "mazaru" ? mazaru.details : MazaruDetails(),
                partySize: partySize,
                stopNumber: nil,
                audience: postAudience.rawValue
            )
            _ = try await GuestPostRepository.shared.createPost(userId: userId, draft: draft)
            message = "投稿したよ"
            resetFlow()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func parseBody(_ raw: String) -> (comment: String, hashtags: [String]) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let tags = trimmed
            .split(whereSeparator: { $0.isWhitespace })
            .filter { $0.hasPrefix("#") }
            .map(String.init)
        let comment = String(trimmed.prefix(140))
        return (comment, tags)
    }

    private func resetFlow() {
        step = .shopSearch
        selectedShopId = nil
        selectedPlace = nil
        shopQuery = ""
        places = []
        clearImages()
        clearVideo()
        bodyText = ""
        mazaruSettings = .initial()
        partySize = nil
        postAudience = .network
    }
}

struct GuestPostView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var model = GuestPostViewModel()
    @ObservedObject private var location = LocationService.shared
    @State private var showLocationIntro = false
    @State private var showMazaruDetails = false

    var body: some View {
        NavigationStack {
            ZStack {
                MazareTheme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    PostComposeProgressView(current: model.step)

                    stepContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle("投稿")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                composeFooter
            }
            .task {
                #if DEBUG
                applyDebugSnapshotFixtureIfNeeded()
                #endif
                if let userId = appState.userId {
                    model.checkinShop = await CheckinRepository.shared.fetchActiveCheckinShopId(userId: userId)
                }
            }
            .fullScreenCover(isPresented: $showLocationIntro) {
                locationIntroSheet
            }
            .sheet(isPresented: $showMazaruDetails) {
                NavigationStack {
                    ScrollView {
                        PostMazaruPickerView(settings: $model.mazaruSettings)
                            .padding()
                    }
                    .background(MazareTheme.background)
                    .navigationTitle("合流の詳細")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("閉じる") { showMazaruDetails = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch model.step {
        case .shopSearch:
            shopSearchStep
        case .shopPick:
            shopPickStep
        case .media:
            mediaStep
        case .comment:
            commentStep
        case .merge:
            mergeStep
        case .party:
            partyStep
        case .audience:
            audienceStep
        case .preview:
            previewStep
        }
    }

    // MARK: - Shop search

    private var shopSearchStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("どこで飲んでる？")
                .font(.title.bold())
                .foregroundStyle(MazareTheme.foreground)

            TextField("お店名・エリア", text: $model.shopQuery)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.body)
                .foregroundStyle(MazareTheme.foreground)
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(MazareTheme.muted.opacity(0.35)).frame(height: 1)
                }
                .onSubmit { Task { await model.searchPlaces() } }

            if model.loadingPlaces {
                HStack(spacing: 8) {
                    ProgressView().tint(MazareTheme.muted)
                    Text("探してる…")
                        .font(.subheadline)
                        .foregroundStyle(MazareTheme.muted)
                }
            }

            Button("近くのお店を見る") {
                beginNearbyFlow()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(MazareTheme.accent)

            if let error = model.error {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red.opacity(0.9))
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    // MARK: - Shop pick

    private var shopPickStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("この中どこ？")
                    .font(.title.bold())
                    .foregroundStyle(MazareTheme.foreground)

                if let checkin = model.checkinShop {
                    composeChip(
                        emoji: "📍",
                        title: checkin.name,
                        subtitle: "いまここ · チェックイン中",
                        selected: model.selectedShopId == checkin.shopId
                    ) {
                        model.useCheckinShop()
                    }
                }

                if model.places.isEmpty && !model.loadingPlaces {
                    Text("まだ候補がない → 検索に戻って探してね")
                        .font(.subheadline)
                        .foregroundStyle(MazareTheme.muted)
                } else {
                    FlowLayout(spacing: 10) {
                        ForEach(model.places) { place in
                            let active = place.shopId == model.selectedShopId
                            composeChip(
                                emoji: "🍻",
                                title: place.name,
                                subtitle: placeDistanceSubtitle(place),
                                selected: active,
                                enabled: place.shopId != nil
                            ) {
                                model.selectPlace(place)
                            }
                        }
                    }
                }

                if model.locationDenied {
                    Text("位置情報をオンにすると近くのお店が出るよ")
                        .font(.footnote)
                        .foregroundStyle(MazareTheme.muted)
                }

                if let name = model.selectedShopName, model.selectedShopId != nil {
                    HStack {
                        Text("選択中 · \(name)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(MazareTheme.foreground)
                        Spacer()
                        Button("選び直す") {
                            model.selectedShopId = nil
                            model.selectedPlace = nil
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(MazareTheme.muted)
                    }
                }

                if let error = model.error {
                    Text(error).font(.footnote).foregroundStyle(.red.opacity(0.9))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Media

    private var mediaStep: some View {
        VStack(spacing: 0) {
            mediaHero
                .frame(maxWidth: .infinity)
                .frame(height: mediaHeroHeight)

            VStack(alignment: .leading, spacing: 20) {
                Text("写真や動画は？")
                    .font(.title.bold())
                    .foregroundStyle(MazareTheme.foreground)

                if let name = model.selectedShopName {
                    Text(name)
                        .font(.subheadline)
                        .foregroundStyle(MazareTheme.muted)
                        .lineLimit(1)
                }

                HStack(spacing: 10) {
                    PhotosPicker(selection: $model.imageItems, maxSelectionCount: 3, matching: .images) {
                        composeChipLabel(
                            emoji: "📷",
                            title: "写真",
                            subtitle: "\(model.imageDatas.count)/3",
                            selected: !model.imageDatas.isEmpty
                        )
                    }
                    .onChange(of: model.imageItems) { _, _ in
                        Task { await model.loadImages() }
                    }

                    PhotosPicker(
                        selection: Binding(
                            get: { model.videoItem.map { [$0] } ?? [] },
                            set: { model.videoItem = $0.first }
                        ),
                        maxSelectionCount: 1,
                        matching: .videos
                    ) {
                        composeChipLabel(
                            emoji: "🎬",
                            title: "動画",
                            subtitle: model.videoData == nil ? "0/1" : "1/1",
                            selected: model.videoData != nil
                        )
                    }
                    .onChange(of: model.videoItem) { _, _ in
                        Task { await model.loadVideo() }
                    }
                }

                if model.videoData != nil || !model.imageDatas.isEmpty {
                    Button("すべて削除") {
                        model.clearImages()
                        model.clearVideo()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(MazareTheme.muted)
                }

                if let error = model.error {
                    Text(error).font(.footnote).foregroundStyle(.red.opacity(0.9))
                }
            }
            .padding(20)

            Spacer(minLength: 0)
        }
    }

  @ViewBuilder
    private var mediaHero: some View {
        ZStack {
            if let preview = model.imagePreviews.first {
                Image(uiImage: preview)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            } else if let player = model.videoPlayer {
                VideoPlayer(player: player)
                    .disabled(true)
            } else {
                MazareTheme.card
                Text("写真か動画を選んでね")
                    .font(.subheadline)
                    .foregroundStyle(MazareTheme.muted)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if !model.imageDatas.isEmpty || model.videoData != nil {
                Text("プレビュー")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.75), radius: 6, y: 2)
                    .padding(12)
            }
        }
    }

    private var mediaHeroHeight: CGFloat {
        MazareTheme.palette == .refreshed ? 360 : 320
    }

    // MARK: - Comment

    private var commentStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("ひとこと足す？")
                .font(.title.bold())
                .foregroundStyle(MazareTheme.foreground)

            TextField("ひとこと… #タグもここに", text: $model.bodyText, axis: .vertical)
                .lineLimit(4 ... 8)
                .font(.body)
                .foregroundStyle(MazareTheme.foreground)
                .padding(.vertical, 12)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(MazareTheme.muted.opacity(0.35)).frame(height: 1)
                }

            Button("スキップ") {
                model.bodyText = ""
                model.goNext()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(MazareTheme.muted)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    // MARK: - Merge

    private var mergeStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("誰かと合流する？")
                .font(.title.bold())
                .foregroundStyle(MazareTheme.foreground)

            HStack(spacing: 10) {
                composeChip(
                    emoji: "🙌",
                    title: "マザる",
                    subtitle: "合流歓迎",
                    selected: model.mazaruSettings.mode == "mazaru"
                ) {
                    model.mazaruSettings.mode = "mazaru"
                }
                composeChip(
                    emoji: "🌙",
                    title: "マザらない",
                    subtitle: "身内だけ",
                    selected: model.mazaruSettings.mode == "mazaranai"
                ) {
                    model.mazaruSettings.mode = "mazaranai"
                    model.mazaruSettings.details = MazaruDetails()
                }
            }

            if model.mazaruSettings.mode == "mazaru" {
                Button("合流の詳細を設定") {
                    showMazaruDetails = true
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(MazareTheme.muted)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    // MARK: - Party

    private var partyStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("何人？")
                .font(.title.bold())
                .foregroundStyle(MazareTheme.foreground)

            FlowLayout(spacing: 10) {
                ForEach(1 ... 10, id: \.self) { n in
                    let label = n == 10 ? "10人+" : "\(n)人"
                    composeChip(
                        emoji: "👥",
                        title: label,
                        subtitle: nil,
                        selected: model.partySize == n
                    ) {
                        model.partySize = model.partySize == n ? nil : n
                    }
                }
            }

            Button("未設定のまま") {
                model.partySize = nil
                model.goNext()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(MazareTheme.muted)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    // MARK: - Audience

    private var audienceStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("誰に見せる？")
                .font(.title.bold())
                .foregroundStyle(MazareTheme.foreground)

            HStack(spacing: 10) {
                composeChip(
                    emoji: "🌍",
                    title: "みんなに公開",
                    subtitle: nil,
                    selected: model.postAudience == .network
                ) {
                    model.postAudience = .network
                }
                composeChip(
                    emoji: "🍻",
                    title: "飲み友だけ",
                    subtitle: nil,
                    selected: model.postAudience == .buddies
                ) {
                    model.postAudience = .buddies
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    // MARK: - Preview

    private var previewStep: some View {
        ZStack(alignment: .bottom) {
            Group {
                if let preview = model.imagePreviews.first {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFill()
                } else if let player = model.videoPlayer {
                    VideoPlayer(player: player)
                        .disabled(true)
                } else {
                    MazareTheme.card
                }
            }
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12) {
                if let name = model.selectedShopName {
                    Text(name)
                        .font(.headline.bold())
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.8), radius: 6, y: 2)
                }

                previewFactLine

                FlowLayout(spacing: 8) {
                    if let mode = model.mazaruSettings.mode {
                        miniChip(mode == "mazaru" ? "🙌 合流歓迎" : "🌙 身内だけ")
                    }
                    if let party = model.partySize {
                        miniChip("👥 \(party)人で飲み中")
                    }
                    miniChip(model.postAudience == .buddies ? "🍻 飲み友だけ" : "🌍 みんなに公開")
                }

                if let message = model.message {
                    Text(message)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.green)
                }
                if let error = model.error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red.opacity(0.95))
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial)
        }
    }

    private var previewFactLine: some View {
        let partyText = model.partySize.map { "\($0)人で飲み中" } ?? "人数は未設定"
        let mergeText = model.mazaruSettings.mode == "mazaru" ? "合流OK" : "合流なし"
        return Text("\(partyText) · \(mergeText)")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.75), radius: 6, y: 2)
    }

    // MARK: - Location intro

    private var locationIntroSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 28) {
                Spacer(minLength: 40)
                Text("近くのお店を見る？")
                    .font(.title.bold())
                    .foregroundStyle(MazareTheme.foreground)
                Text("許可すると 0.8km くらいのお店が出るよ")
                    .font(.subheadline)
                    .foregroundStyle(MazareTheme.muted)
                Spacer()
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(MazareTheme.background)
            .safeAreaInset(edge: .bottom) {
                Button("次へ") {
                    showLocationIntro = false
                    Task { await model.loadNearby(location: location) }
                }
                .buttonStyle(MazarePrimaryButtonStyle())
                .padding(20)
                .background(MazareTheme.background)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { showLocationIntro = false }
                }
            }
        }
    }

    // MARK: - Footer

    private var composeFooter: some View {
        VStack(spacing: 12) {
            if model.step != .shopSearch {
                Button("戻る") {
                    model.goBack()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(MazareTheme.muted)
            }

            Button {
                Task { await primaryAction() }
            } label: {
                Text(primaryButtonTitle)
            }
            .buttonStyle(MazarePrimaryButtonStyle())
            .disabled(!model.canAdvance || model.submitting)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(MazareTheme.background)
    }

    private var primaryButtonTitle: String {
        if model.submitting { return "送信中…" }
        switch model.step {
        case .shopSearch: return "検索する"
        case .shopPick: return "次へ"
        case .media: return "次へ"
        case .comment: return "次へ"
        case .merge, .party, .audience: return "次へ"
        case .preview: return "投稿する"
        }
    }

    private func primaryAction() async {
        switch model.step {
        case .shopSearch:
            await model.searchPlaces()
        case .shopPick, .media, .comment, .merge, .party, .audience:
            model.goNext()
        case .preview:
            await model.submit(userId: appState.userId)
        }
    }

    private func beginNearbyFlow() {
        let status = location.authorization
        if status == .notDetermined {
            showLocationIntro = true
            return
        }
        Task { await model.loadNearby(location: location) }
    }

    private func placeDistanceSubtitle(_ place: PlaceSummary) -> String? {
        if place.latitude == 0, place.longitude == 0 {
            if let text = place.openHoursText, !text.isEmpty { return text }
            return place.address.isEmpty ? nil : place.address
        }
        guard let coord = location.coordinate else { return nil }
        let from = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
        let to = CLLocation(latitude: place.latitude, longitude: place.longitude)
        let meters = from.distance(from: to)
        if meters < 1000 {
            return String(format: "%.0fm", meters)
        }
        return String(format: "%.1fkm", meters / 1000)
    }

    // MARK: - Chips

    private func composeChip(
        emoji: String,
        title: String,
        subtitle: String?,
        selected: Bool,
        enabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            composeChipLabel(emoji: emoji, title: title, subtitle: subtitle, selected: selected)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }

    private func composeChipLabel(emoji: String, title: String, subtitle: String?, selected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(emoji)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(MazareTheme.foreground)
            }
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(MazareTheme.muted)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(selected ? MazareTheme.card : Color.clear)
        .overlay(
            RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous)
                .stroke(selected ? MazareTheme.accent : MazareTheme.muted.opacity(0.45), lineWidth: selected ? 2 : 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous))
    }

    #if DEBUG
    private func applyDebugSnapshotFixtureIfNeeded() {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-GuestPostSnapshotMedia") || args.contains("-GuestPostSnapshotPreview") else { return }
        model.selectedShopId = "snapshot-shop"
        model.selectedPlace = PlaceSummary(
            googlePlaceId: "snapshot",
            name: "渋谷の立ち飲み 0.8km",
            address: "東京都渋谷区",
            latitude: 35.659,
            longitude: 139.700,
            types: [],
            openHoursText: nil,
            photoUrl: nil,
            shopId: "snapshot-shop"
        )
        let size = CGSize(width: 800, height: 1000)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            UIColor(red: 0.15, green: 0.12, blue: 0.1, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
        }
        model.imagePreviews = [image]
        model.imageDatas = [image.jpegData(compressionQuality: 0.85) ?? Data()]
        model.partySize = 3
        model.mazaruSettings.mode = "mazaru"
        model.bodyText = "いい感じ🍻"
        if args.contains("-GuestPostSnapshotMedia") {
            model.step = .media
        } else {
            model.step = .preview
        }
    }
    #endif

    private func miniChip(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.bold))
            .foregroundStyle(MazareTheme.foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(MazareTheme.card.opacity(0.9))
            .clipShape(Capsule())
    }
}

// MARK: - Before / After 比較用プレビュー

#if DEBUG
struct GuestPostLegacyShopReferenceView: View {
    @State private var query = "渋谷"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("どこで飲んでる？")
                .font(.title3.weight(.black))
            HStack {
                TextField("お店名・エリアで検索", text: $query)
                Button("検索") {}
                    .foregroundStyle(Color(red: 1, green: 61 / 255, blue: 0))
            }
            .padding(12)
            .background(Color(red: 17 / 255, green: 17 / 255, blue: 24 / 255))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            Button("現在地から近くのお店") {}
                .buttonStyle(MazareSecondaryButtonStyle())
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.1))
                .frame(height: 56)
                .overlay(Text("リスト形式の店候補").font(.caption).foregroundStyle(.gray))
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 8 / 255, green: 8 / 255, blue: 16 / 255))
    }
}

private struct GuestPostVisualComparisonView: View {
    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 4) {
                Text("Before · legacy").font(.caption2).foregroundStyle(.secondary)
                GuestPostLegacyShopReferenceView()
            }
            VStack(spacing: 4) {
                Text("After · refreshed").font(.caption2).foregroundStyle(.secondary)
                GuestPostView()
                    .environmentObject(AppState())
                    .onAppear { MazareTheme.palette = .refreshed }
            }
        }
        .frame(width: 780, height: 480)
    }
}

#Preview("GuestPost — After (shop search)") {
    GuestPostView()
        .environmentObject(AppState())
        .onAppear { MazareTheme.palette = .refreshed }
}

#Preview("GuestPost — Before (legacy reference)") {
    GuestPostLegacyShopReferenceView()
        .onAppear { MazareTheme.palette = .legacy }
}

#Preview("GuestPost — Before / After") {
    GuestPostVisualComparisonView()
        .environmentObject(AppState())
}
#endif

private extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}