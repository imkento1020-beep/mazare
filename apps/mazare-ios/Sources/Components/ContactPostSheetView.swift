import SwiftUI

private let contactTemplates = [
    "こんばんは！盛り上がってますね！もしよければ一緒に飲みたいです！",
    "雰囲気すごく良いですね！今からそのお店行きたいんですが、入れそうですか？",
    "こんばんは！投稿見てそのお店の雰囲気が気になりました。今の混み具合ってどんな感じですか？",
]

struct ContactPostSheetView: View {
    let shopName: String
    let authorName: String
    let submitting: Bool
    let onSubmit: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var message = contactTemplates[0]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("\(authorName)さん（\(shopName)）に連絡します")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(MazareTheme.foreground)

                    FlowLayout(spacing: 8) {
                        ForEach(contactTemplates, id: \.self) { tpl in
                            Button {
                                message = tpl
                            } label: {
                                Text(tpl.count > 18 ? String(tpl.prefix(16)) + "…" : tpl)
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(message == tpl ? Color(hex: 0x00E87A).opacity(0.12) : MazareTheme.card)
                                    .foregroundStyle(message == tpl ? Color(hex: 0x00E87A) : MazareTheme.muted)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("メッセージ")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(MazareTheme.muted)

                    TextField("メッセージ", text: $message, axis: .vertical)
                        .lineLimit(4 ... 8)
                        .padding(12)
                        .background(MazareTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Button {
                        onSubmit(message.trimmingCharacters(in: .whitespacesAndNewlines))
                    } label: {
                        Text(submitting ? "送信中…" : "連絡を送る")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(MazarePrimaryButtonStyle())
                    .disabled(submitting || message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding()
            }
            .background(MazareTheme.background)
            .navigationTitle("連絡する")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
        .onAppear { message = contactTemplates[0] }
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