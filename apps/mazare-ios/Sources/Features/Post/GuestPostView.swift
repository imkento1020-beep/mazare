import PhotosUI
import SwiftUI
import AVKit

@MainActor
final class GuestPostViewModel: ObservableObject {
    @Published var step: PostComposeStep = .shop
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

    var canGoNext: Bool {
        switch step {
        case .shop: return selectedShopId != nil
        case .media: return !imageDatas.isEmpty || videoData != nil
        case .finish: return true
        }
    }

    func goNext() {
        guard let next = PostComposeStep(rawValue: step.rawValue + 1) else { return }
        step = next
    }

    func goBack() {
        guard let prev = PostComposeStep(rawValue: step.rawValue - 1) else { return }
        step = prev
    }

    func selectPlace(_ place: PlaceSummary) {
        guard let shopId = place.shopId else {
            error = "店舗情報を準備中です。別の候補を選ぶか、検索し直してください。"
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
        } catch {
            if let placesError = error as? PlacesAPIError, case .empty = placesError {
                self.error = placesError.localizedDescription
                places = []
            } else {
                self.error = error.localizedDescription
            }
        }
    }

    func searchPlaces() async {
        let query = shopQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            error = "2文字以上で検索してください"
            return
        }

        loadingPlaces = true
        error = nil
        defer { loadingPlaces = false }

        do {
            let found = try await PlacesAPIClient.shared.searchPlaces(query: query)
            places = found
            if found.isEmpty {
                error = "該当するお店が見つかりませんでした。店名や住所でもう一度試してください。"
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

    func removeImage(at index: Int) {
        guard imageDatas.indices.contains(index) else { return }
        imageDatas.remove(at: index)
        if imagePreviews.indices.contains(index) {
            imagePreviews.remove(at: index)
        }
        if imageItems.indices.contains(index) {
            imageItems.remove(at: index)
        }
    }

    func submit(userId: String?) async {
        guard let userId else {
            error = "投稿にはログインが必要です"
            return
        }
        guard let shopId = selectedShopId else {
            error = "お店を選んでください"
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
            message = "投稿しました。ホームに反映されます。"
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
        step = .shop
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

private enum FinishToolSheet: String, Identifiable {
    case comment
    case mood
    case party
    case audience

    var id: String { rawValue }
}

struct GuestPostView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var model = GuestPostViewModel()
    @ObservedObject private var location = LocationService.shared
    @State private var activeSheet: FinishToolSheet?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PostComposeProgressView(current: model.step)

                Group {
                    switch model.step {
                    case .shop, .media:
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                switch model.step {
                                case .shop: shopStep
                                case .media: mediaStep
                                case .finish: EmptyView()
                                }
                            }
                            .padding()
                        }
                    case .finish:
                        finishStep
                    }
                }

                footerBar
            }
            .background(MazareTheme.background)
            .navigationTitle("投稿")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                if let userId = appState.userId {
                    model.checkinShop = await CheckinRepository.shared.fetchActiveCheckinShopId(userId: userId)
                }
            }
            .sheet(item: $activeSheet) { sheet in
                NavigationStack {
                    ScrollView {
                        sheetContent(sheet)
                            .padding()
                    }
                    .background(MazareTheme.background)
                    .navigationTitle(sheetTitle(sheet))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("完了") { activeSheet = nil }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    private var shopStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("どこのお店？")
                .font(.title3.weight(.black))
            Text("今夜シェアするお店を選んでください")
                .font(.footnote)
                .foregroundStyle(MazareTheme.muted)

            if let checkin = model.checkinShop, checkin.shopId != model.selectedShopId {
                Button {
                    model.useCheckinShop()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("チェックイン中: \(checkin.name)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color(hex: 0x00E87A))
                        Text("タップしてこの店で続ける")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(MazareTheme.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Color(hex: 0x00E87A).opacity(0.1))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0x00E87A).opacity(0.35)))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(MazareTheme.muted)
                    TextField("お店名・エリアで検索", text: $model.shopQuery)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { Task { await model.searchPlaces() } }
                }
                .padding(12)
                .background(MazareTheme.card)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button {
                    Task { await model.searchPlaces() }
                } label: {
                    Text(model.loadingPlaces ? "…" : "検索")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(MazareTheme.accent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(MazareTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(model.loadingPlaces)
            }

            Button {
                Task { await model.loadNearby(location: location) }
            } label: {
                Label("現在地から近くのお店", systemImage: "mappin.and.ellipse")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(MazareSecondaryButtonStyle())
            .disabled(model.loadingPlaces)

            if model.locationDenied {
                Text("位置情報の利用が許可されていません。設定アプリからオンにしてください。")
                    .font(.caption)
                    .foregroundStyle(MazareTheme.muted)
            }

            if model.loadingPlaces {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("お店を検索しています")
                        .font(.caption)
                        .foregroundStyle(MazareTheme.muted)
                }
                .padding(.vertical, 8)
            }

            if let name = model.selectedShopName, model.selectedShopId != nil {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(MazareTheme.accent)
                    Text("選択中: \(name)")
                        .font(.subheadline.weight(.bold))
                    Spacer()
                    Button("解除") {
                        model.selectedShopId = nil
                        model.selectedPlace = nil
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(MazareTheme.accent)
                }
                .padding(12)
                .background(MazareTheme.accent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if !model.places.isEmpty {
                ForEach(model.places) { place in
                    let active = place.shopId == model.selectedShopId
                    Button {
                        model.selectPlace(place)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(place.name)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(MazareTheme.foreground)
                            Text(place.address.isEmpty ? "店舗情報を準備中…" : place.address)
                                .font(.caption)
                                .foregroundStyle(MazareTheme.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(active ? MazareTheme.accent.opacity(0.12) : MazareTheme.card)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(active ? MazareTheme.accent.opacity(0.5) : Color.white.opacity(0.1), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(place.shopId == nil)
                    .opacity(place.shopId == nil ? 0.7 : 1)
                }
            }

            if let error = model.error {
                Text(error).font(.footnote).foregroundStyle(.red.opacity(0.9))
            }
        }
    }

    private var mediaStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("今夜の1枚")
                .font(.title3.weight(.black))
            if let name = model.selectedShopName {
                Text(name)
                    .font(.footnote)
                    .foregroundStyle(MazareTheme.muted)
                    .lineLimit(1)
            }

            HStack {
                Spacer()
                mediaBadge(
                    title: "動画 \(model.videoData == nil ? 0 : 1)/1",
                    active: model.videoData != nil,
                    activeColor: MazareTheme.accent
                )
                mediaBadge(
                    title: "写真 \(model.imageDatas.count)/3",
                    active: !model.imageDatas.isEmpty,
                    activeColor: Color(hex: 0xFFAA00)
                )
            }

            HStack(spacing: 10) {
                PhotosPicker(selection: $model.imageItems, maxSelectionCount: 3, matching: .images) {
                    mediaTile(title: "ライブラリ", systemImage: "photo.on.rectangle", accent: false)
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
                    mediaTile(title: "動画", systemImage: "video.fill", accent: true)
                }
                .onChange(of: model.videoItem) { _, _ in
                    Task { await model.loadVideo() }
                }
            }

            Text("写真は最大3枚 · 動画は1本 · 選び直すときは下の×または「すべて削除」")
                .font(.caption2)
                .foregroundStyle(MazareTheme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

            if model.videoData != nil || !model.imageDatas.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("選択中のメディア")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(MazareTheme.muted)
                        Spacer()
                        Button("すべて削除") {
                            model.clearImages()
                            model.clearVideo()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(MazareTheme.accent)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            if let player = model.videoPlayer {
                                ZStack(alignment: .topTrailing) {
                                    VideoPlayer(player: player)
                                        .frame(width: 120, height: 140)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    removeButton { model.clearVideo() }
                                }
                            }

                            ForEach(Array(model.imagePreviews.enumerated()), id: \.offset) { index, image in
                                ZStack(alignment: .topTrailing) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 120, height: 140)
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    removeButton { model.removeImage(at: index) }
                                }
                            }
                        }
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [6]))
                    .foregroundStyle(Color.white.opacity(0.15))
                    .frame(height: 100)
                    .overlay {
                        Text("まだメディアが選択されていません")
                            .font(.caption)
                            .foregroundStyle(MazareTheme.muted)
                    }
            }
        }
    }

    private var finishStep: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let preview = model.imagePreviews.first {
                Image(uiImage: preview)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
            } else if let player = model.videoPlayer {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            }

            LinearGradient(
                colors: [.clear, MazareTheme.background.opacity(0.9)],
                startPoint: .center,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack {
                if let name = model.selectedShopName {
                    Text(name)
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.black.opacity(0.45))
                        .clipShape(Capsule())
                        .padding(.top, 8)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)

            VStack(spacing: 12) {
                finishRailButton(
                    label: "コメント",
                    systemImage: "text.bubble",
                    active: activeSheet == .comment || !model.bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    activeSheet = .comment
                }
                finishRailButton(
                    label: "マザる",
                    systemImage: model.mazaruSettings.mode == "mazaru" ? "person.2.fill" : "person.2",
                    active: activeSheet == .mood || model.mazaruSettings.hasSelection
                ) {
                    activeSheet = .mood
                }
                finishRailButton(
                    label: "公開",
                    systemImage: "globe",
                    active: activeSheet == .audience || model.postAudience == .buddies,
                    badge: model.postAudience == .buddies ? "友" : "全"
                ) {
                    activeSheet = .audience
                }
                finishRailButton(
                    label: "誰と",
                    systemImage: "person.3",
                    active: activeSheet == .party || model.partySize != nil,
                    badge: model.partySize.map(String.init)
                ) {
                    activeSheet = .party
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            .padding(.trailing, 12)

            if let message = model.message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.green)
                    .padding(.bottom, 80)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            if let error = model.error {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red.opacity(0.95))
                    .padding(.horizontal)
                    .padding(.bottom, 80)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            if model.step != .shop {
                Button("戻る") { model.goBack() }
                    .buttonStyle(MazareSecondaryButtonStyle())
            }
            if model.step == .finish {
                Button {
                    Task { await model.submit(userId: appState.userId) }
                } label: {
                    Text(model.submitting ? "送信中…" : "投稿する")
                }
                .buttonStyle(MazarePrimaryButtonStyle())
                .disabled(model.submitting || !model.canGoNext)
            } else {
                Button("次へ") { model.goNext() }
                    .buttonStyle(MazarePrimaryButtonStyle())
                    .disabled(!model.canGoNext)
            }
        }
        .padding()
        .background(MazareTheme.card.opacity(0.95))
    }

    @ViewBuilder
    private func sheetContent(_ sheet: FinishToolSheet) -> some View {
        switch sheet {
        case .comment:
            Text("今夜のひとこと（任意）")
                .font(.caption.weight(.bold))
                .foregroundStyle(MazareTheme.muted)
            TextField("今夜のひとこと… #タグもこの欄に", text: $model.bodyText, axis: .vertical)
                .lineLimit(4 ... 8)
                .padding(12)
                .background(MazareTheme.card)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        case .mood:
            PostMazaruPickerView(settings: $model.mazaruSettings)
        case .party:
            Text("一緒にいる人数がわかると、雰囲気が伝わりやすくなります。未設定でも投稿できます。")
                .font(.caption)
                .foregroundStyle(MazareTheme.muted)
            partySizePicker
        case .audience:
            Text("知らない人とつながりたいときは「みんなに公開」、身内だけには「飲み友だけ」を選んでください。")
                .font(.caption)
                .foregroundStyle(MazareTheme.muted)
            audiencePicker
        }
    }

    private var audiencePicker: some View {
        VStack(spacing: 10) {
            ForEach([PostAudience.network, PostAudience.buddies], id: \.rawValue) { item in
                Button {
                    model.postAudience = item
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item == .network ? "みんなに公開" : "飲み友だけ")
                            .font(.subheadline.weight(.bold))
                        Text(item == .network ? "ネットワーク全体に届きます" : "相互承認した飲み友にだけ表示")
                            .font(.caption)
                            .foregroundStyle(MazareTheme.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(model.postAudience == item ? Color(hex: 0x00E87A).opacity(0.12) : MazareTheme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(model.postAudience == item ? Color(hex: 0x00E87A).opacity(0.5) : Color.white.opacity(0.08))
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var partySizePicker: some View {
        HStack(spacing: 16) {
            Button {
                if let current = model.partySize {
                    model.partySize = max(1, current - 1)
                }
            } label: {
                Text("−")
                    .font(.title3.weight(.bold))
                    .frame(width: 44, height: 44)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            Text(model.partySize.map { "\($0)" } ?? "—")
                .font(.title2.weight(.black))
                .foregroundStyle(Color(hex: 0x00E87A))
                .frame(minWidth: 48)
            Button {
                model.partySize = min(10, (model.partySize ?? 0) + 1)
                if model.partySize == 0 { model.partySize = 1 }
            } label: {
                Text("+")
                    .font(.title3.weight(.bold))
                    .frame(width: 44, height: 44)
                    .background(MazareTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            if model.partySize != nil {
                Button("クリア") { model.partySize = nil }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(MazareTheme.muted)
            }
        }
    }

    private func sheetTitle(_ sheet: FinishToolSheet) -> String {
        switch sheet {
        case .comment: return "コメント・タグ"
        case .mood: return "今夜マザる？"
        case .party: return "誰と？（任意）"
        case .audience: return "公開範囲"
        }
    }

    private func mediaBadge(title: String, active: Bool, activeColor: Color) -> some View {
        Text(title)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(active ? activeColor.opacity(0.15) : MazareTheme.card)
            .foregroundStyle(active ? activeColor : MazareTheme.muted)
            .clipShape(Capsule())
    }

    private func mediaTile(title: String, systemImage: String, accent: Bool) -> some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.title2)
            Text(title)
                .font(.caption.weight(.bold))
        }
        .foregroundStyle(accent ? MazareTheme.accent : MazareTheme.foreground)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 120)
        .background(accent ? MazareTheme.accent.opacity(0.1) : MazareTheme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(accent ? MazareTheme.accent.opacity(0.35) : Color.white.opacity(0.15))
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func removeButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .padding(6)
                .background(.black.opacity(0.7))
                .clipShape(Circle())
        }
        .padding(6)
    }

    private func finishRailButton(
        label: String,
        systemImage: String,
        active: Bool,
        badge: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack {
                Image(systemName: systemImage)
                    .font(.body.weight(.semibold))
                if let badge {
                    Text(badge)
                        .font(.caption2.weight(.black))
                }
            }
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(active ? MazareTheme.accent.opacity(0.35) : Color.black.opacity(0.45))
            .overlay(Circle().stroke(active ? MazareTheme.accent.opacity(0.6) : Color.white.opacity(0.15)))
            .clipShape(Circle())
            .accessibilityLabel(label)
        }
        .buttonStyle(.plain)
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