import AVKit
import CoreLocation
import PhotosUI
import SwiftUI

@MainActor
final class GuestPostViewModel: ObservableObject {
    @Published var step: PostComposeStep = GuestPostViewModel.initialComposeStep()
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

    #if DEBUG
    static var composePreviewEnabled: Bool {
        ProcessInfo.processInfo.environment["COMPOSE_PREVIEW"] == "1"
    }

    static func initialComposeStep() -> PostComposeStep {
        guard composePreviewEnabled,
              let raw = ProcessInfo.processInfo.environment["COMPOSE_STEP"].flatMap(Int.init),
              let step = PostComposeStep(rawValue: raw)
        else {
            return .shopSearch
        }
        return step
    }

    func applyComposePreviewFixtureIfNeeded() {
        guard Self.composePreviewEnabled else { return }

        switch step {
        case .shopPick:
            if places.isEmpty {
                places = [
                    PlaceSummary(
                        googlePlaceId: "preview-1",
                        name: "居酒屋サンプル 渋谷店",
                        address: "東京都渋谷区",
                        latitude: 35.659,
                        longitude: 139.700,
                        types: [],
                        openHoursText: "18:00–24:00",
                        photoUrl: nil,
                        shopId: "preview-shop-1"
                    ),
                    PlaceSummary(
                        googlePlaceId: "preview-2",
                        name: "Bar Orange",
                        address: "東京都渋谷区",
                        latitude: 35.661,
                        longitude: 139.702,
                        types: [],
                        openHoursText: nil,
                        photoUrl: nil,
                        shopId: "preview-shop-2"
                    ),
                ]
            }
        case .media:
            selectedShopId = "preview-shop-1"
            selectedPlace = places.first
        case .details:
            selectedShopId = "preview-shop-1"
            bodyText = "初めて来たお店です。雰囲気がよかったです #渋谷"
            mazaruSettings.mode = "mazaru"
            partySize = 4
        case .audience, .preview:
            selectedShopId = "preview-shop-1"
            selectedPlace = places.first ?? PlaceSummary(
                googlePlaceId: "preview-1",
                name: "居酒屋サンプル 渋谷店",
                address: "",
                latitude: 0,
                longitude: 0,
                types: [],
                openHoursText: nil,
                photoUrl: nil,
                shopId: "preview-shop-1"
            )
            bodyText = "初めて来たお店です。"
            mazaruSettings.mode = "mazaranai"
            partySize = 3
        default:
            break
        }
    }
    #else
    static func initialComposeStep() -> PostComposeStep { .shopSearch }
    #endif

    var canAdvance: Bool {
        switch step {
        case .shopSearch:
            return true
        case .shopPick:
            return selectedShopId != nil
        case .media:
            return !imageDatas.isEmpty || videoData != nil
        case .details, .audience, .preview:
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
            error = "このお店は準備中です。別のお店を選んでください。"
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
                self.error = UserFacingError.message(for: placesError, context: .search)
                places = []
            } else {
                self.error = UserFacingError.message(for: error, context: .search)
            }
            step = .shopPick
        }
    }

    func searchPlaces() async {
        let query = shopQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            error = "2文字以上で入力してください。"
            return
        }

        loadingPlaces = true
        error = nil
        defer { loadingPlaces = false }

        do {
            let found = try await PlacesAPIClient.shared.searchPlaces(query: query)
            places = found
            if found.isEmpty {
                error = "見つかりませんでした。別のキーワードで検索してください。"
            } else {
                step = .shopPick
            }
        } catch {
            self.error = UserFacingError.message(for: error, context: .search)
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
            error = "投稿するにはログインが必要です。"
            return
        }
        guard let shopId = selectedShopId else {
            error = "お店を選んでください。"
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
            message = "投稿しました。"
            resetFlow()
        } catch {
            self.error = UserFacingError.message(for: error, context: .save)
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

private enum ComposeLayout {
    static let horizontalPadding: CGFloat = 20
    static let heroHeight: CGFloat = 280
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
                model.applyComposePreviewFixtureIfNeeded()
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
        case .details:
            detailsStep
        case .audience:
            audienceStep
        case .preview:
            previewStep
        }
    }

    // MARK: - Shop search

    private var shopSearchStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("どこのお店で飲みますか？")
                .font(.title2.bold())
                .foregroundStyle(MazareTheme.foreground)

            TextField("店名・エリア", text: $model.shopQuery)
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
                    Text("検索しています…")
                        .font(.subheadline)
                        .foregroundStyle(MazareTheme.muted)
                }
            }

            Button("近くのお店を探す") {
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
        .padding(.horizontal, ComposeLayout.horizontalPadding)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Shop pick

    private var shopPickStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("どのお店ですか？")
                    .font(.title2.bold())
                    .foregroundStyle(MazareTheme.foreground)

                if let checkin = model.checkinShop {
                    composeChip(
                        emoji: "📍",
                        title: checkin.name,
                        subtitle: "チェックイン中",
                        selected: model.selectedShopId == checkin.shopId
                    ) {
                        model.useCheckinShop()
                    }
                }

                if model.places.isEmpty && !model.loadingPlaces {
                    Text("候補がありません。キーワードを変えて検索してください。")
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
                    Text("近くのお店を探すには、設定で位置情報をオンにしてください。")
                        .font(.footnote)
                        .foregroundStyle(MazareTheme.muted)
                }

                if let name = model.selectedShopName, model.selectedShopId != nil {
                    HStack {
                        Text("選択中：\(name)")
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
            .padding(.horizontal, ComposeLayout.horizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Media

    private var mediaStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
            mediaHero
                .frame(maxWidth: .infinity)
                .aspectRatio(3 / 4, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous))

                Text("写真または動画を追加してください")
                    .font(.title2.bold())
                    .foregroundStyle(MazareTheme.foreground)

                if let name = model.selectedShopName {
                    Text(name)
                        .font(.subheadline)
                        .foregroundStyle(MazareTheme.muted)
                        .lineLimit(1)
                }

                FlowLayout(spacing: 10) {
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
                    Button("選択をクリア") {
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
            .padding(.horizontal, ComposeLayout.horizontalPadding)
            .padding(.vertical, 12)
        }
    }

    @ViewBuilder
    private var mediaHero: some View {
        ZStack {
            MazareTheme.card
            if let preview = model.imagePreviews.first {
                Image(uiImage: preview)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let player = model.videoPlayer {
                VideoPlayer(player: player)
                    .disabled(true)
                    .aspectRatio(3 / 4, contentMode: .fit)
            } else {
                Text("写真または動画を選んでください")
                    .font(.subheadline)
                    .foregroundStyle(MazareTheme.muted)
                    .padding()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous))
    }

    // MARK: - Details (comment + merge + party)

    private var detailsStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    detailsSectionTitle("ひとこと（任意）")
                    TextField("感想や #タグ", text: $model.bodyText, axis: .vertical)
                        .lineLimit(3 ... 5)
                        .font(.body)
                        .foregroundStyle(MazareTheme.foreground)
                        .padding(.vertical, 10)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(MazareTheme.muted.opacity(0.35)).frame(height: 1)
                        }
                }

                VStack(alignment: .leading, spacing: 10) {
                    detailsSectionTitle("合流")
                    HStack(spacing: 10) {
                        compactChoice(
                            title: "マザる",
                            selected: model.mazaruSettings.mode == "mazaru"
                        ) {
                            model.mazaruSettings.mode = "mazaru"
                        }
                        compactChoice(
                            title: "マザらない",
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
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(MazareTheme.accent)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    detailsSectionTitle("人数（任意）")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(1 ... 10, id: \.self) { n in
                                let label = n == 10 ? "10+" : "\(n)"
                                compactChoice(
                                    title: label,
                                    selected: model.partySize == n,
                                    compact: true
                                ) {
                                    model.partySize = model.partySize == n ? nil : n
                                }
                            }
                        }
                    }
                }

                if let error = model.error {
                    Text(error).font(.footnote).foregroundStyle(.red.opacity(0.9))
                }
            }
            .padding(.horizontal, ComposeLayout.horizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
    }

    private func detailsSectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(MazareTheme.muted)
    }

    private func compactChoice(
        title: String,
        selected: Bool,
        compact: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(compact ? .subheadline.weight(.semibold) : .body.weight(.semibold))
                .foregroundStyle(selected ? MazareTheme.foreground : MazareTheme.muted)
                .frame(maxWidth: compact ? nil : .infinity)
                .padding(.horizontal, compact ? 14 : 12)
                .padding(.vertical, compact ? 10 : 12)
                .background(selected ? MazareTheme.accent.opacity(0.15) : MazareTheme.card)
                .overlay(
                    Capsule()
                        .stroke(selected ? MazareTheme.accent : MazareTheme.muted.opacity(0.35), lineWidth: 1)
                )
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Audience

    private var audienceStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("公開範囲")
                .font(.title2.bold())
                .foregroundStyle(MazareTheme.foreground)

            VStack(spacing: 10) {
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
        .padding(.horizontal, ComposeLayout.horizontalPadding)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Preview

    private var previewStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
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
                .frame(maxWidth: .infinity)
                .frame(height: ComposeLayout.heroHeight)
                .clipShape(RoundedRectangle(cornerRadius: MazareTheme.cornerRadius, style: .continuous))
                .clipped()

                Text("投稿内容の確認")
                    .font(.title2.bold())
                    .foregroundStyle(MazareTheme.foreground)

                if let name = model.selectedShopName {
                    Text(name)
                        .font(.headline)
                        .foregroundStyle(MazareTheme.foreground)
                }

                Text(previewSummaryLine)
                    .font(.subheadline)
                    .foregroundStyle(MazareTheme.muted)

                FlowLayout(spacing: 8) {
                    if let mode = model.mazaruSettings.mode {
                        miniChip(mode == "mazaru" ? "合流歓迎" : "身内だけ")
                    }
                    if let party = model.partySize {
                        miniChip("\(party)人で飲み中")
                    }
                    miniChip(model.postAudience == .buddies ? "飲み友だけ" : "みんなに公開")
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
            .padding(.horizontal, ComposeLayout.horizontalPadding)
            .padding(.vertical, 12)
            .padding(.bottom, 8)
        }
    }

    private var previewSummaryLine: String {
        let partyText = model.partySize.map { "\($0)人で飲み中" } ?? "人数は未設定"
        let mergeText: String
        switch model.mazaruSettings.mode {
        case "mazaru": mergeText = "合流歓迎"
        case "mazaranai": mergeText = "合流なし"
        default: mergeText = "合流は未設定"
        }
        return "\(partyText) · \(mergeText)"
    }

    // MARK: - Location intro

    private var locationIntroSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 28) {
                Spacer(minLength: 40)
                Text("近くのお店を探します")
                    .font(.title2.bold())
                    .foregroundStyle(MazareTheme.foreground)
                Text("位置情報を許可すると、近くのお店が表示されます。")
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
        VStack(spacing: 0) {
            Divider().overlay(MazareTheme.muted.opacity(0.25))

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
            .padding(.horizontal, ComposeLayout.horizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .background(MazareTheme.background)
    }

    private var primaryButtonTitle: String {
        if model.submitting { return "送信中…" }
        switch model.step {
        case .shopSearch: return "検索する"
        case .shopPick: return "次へ"
        case .media: return "次へ"
        case .details, .audience: return "次へ"
        case .preview: return "投稿する"
        }
    }

    private func primaryAction() async {
        switch model.step {
        case .shopSearch:
            await model.searchPlaces()
        case .shopPick, .media, .details, .audience:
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
                .frame(maxWidth: .infinity, alignment: .leading)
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

private extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}