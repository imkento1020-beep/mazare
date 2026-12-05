import SwiftUI

struct PostMergeContextChip: View {
    let post: VibePost
    var contactAllowed: Bool = false
    var contacted: Bool = false
    var contactBusy: Bool = false
    var onContact: (() -> Void)?
    @State private var showDetail = false

    private var intentLabel: String? {
        let attitude = MergeContextLogic.mergeAttitude(
            mode: post.mazaruMode,
            details: post.mazaruDetails,
            authorMergeAttitude: post.authorMergeAttitude
        )
        return MergeContextLogic.feedIntentLabel(mode: post.mazaruMode, mergeAttitude: attitude)
    }

    private var isOpen: Bool {
        let attitude = MergeContextLogic.mergeAttitude(
            mode: post.mazaruMode,
            details: post.mazaruDetails,
            authorMergeAttitude: post.authorMergeAttitude
        )
        return MergeContextLogic.feedIntentIsOpen(mode: post.mazaruMode, mergeAttitude: attitude)
    }

    var body: some View {
        if post.mazaruMode == "mazaranai" {
            statusCapsule(label: "今夜は身内だけ", isOpen: false)
        } else if MergeContextLogic.shouldShowMergeChip(post: post), let label = intentLabel {
            Button {
                showDetail = true
            } label: {
                statusCapsule(label: label, isOpen: isOpen, showChevron: true)
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showDetail) {
                MergeContextDetailSheet(
                    post: post,
                    contactAllowed: contactAllowed,
                    contacted: contacted,
                    contactBusy: contactBusy,
                    onContact: {
                        showDetail = false
                        onContact?()
                    }
                )
            }
        }
    }

    private func statusCapsule(label: String, isOpen: Bool, showChevron: Bool = false) -> some View {
        HStack(spacing: 6) {
            Image(systemName: isOpen ? "person.2.fill" : "moon.fill")
                .font(.caption.weight(.bold))
            Text(label)
                .font(.caption.weight(.bold))
            if showChevron {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
            }
        }
        .foregroundStyle(isOpen ? Color(red: 0, green: 232 / 255, blue: 122 / 255) : MazareTheme.muted)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(isOpen ? Color.green.opacity(0.12) : Color.white.opacity(0.08))
                .overlay(Capsule().stroke(isOpen ? Color.green.opacity(0.35) : Color.white.opacity(0.15), lineWidth: 1))
        )
    }
}

struct MergeContextDetailSheet: View {
    let post: VibePost
    var contactAllowed: Bool = false
    var contacted: Bool = false
    var contactBusy: Bool = false
    var onContact: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    private var mergeOpen: Bool {
        post.mazaruMode == "mazaru" || post.authorMergeAttitude == "open"
    }

    private var showContactCta: Bool {
        mergeOpen && contactAllowed
    }

    var body: some View {
        NavigationStack {
            List {
                if post.mazaruMode == "mazaru" {
                    Section {
                        Label("合流OK", systemImage: "sparkles")
                            .foregroundStyle(Color(red: 0, green: 232 / 255, blue: 122 / 255))
                    }
                }
                let rows = MergeContextLogic.detailRows(details: post.mazaruDetails)
                if !rows.isEmpty {
                    Section("登録した合流の詳細") {
                        ForEach(rows, id: \.0) { row in
                            LabeledContent(row.0, value: row.1)
                        }
                    }
                }
                if let party = post.partySize, party >= 1 {
                    Section("一緒に飲んでいる人数") {
                        Text("\(party)人")
                    }
                }
                if let vibe = PostFormatters.vibeScaleLabel(post.authorVibeScale) {
                    Section("席の人数感") {
                        Text(vibe)
                    }
                }

                if mergeOpen {
                    Section {
                        Text(
                            "\(post.authorDisplayName ?? "ゲスト")さんと合流したい場合、「連絡する」からメッセージを送れます。相手が承認するとDMが始まります。"
                        )
                        .font(.footnote)
                        .foregroundStyle(MazareTheme.muted)
                    }
                }
            }
            .navigationTitle("今夜の気分")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if showContactCta {
                    Button {
                        dismiss()
                        onContact?()
                    } label: {
                        Text(contacted ? "連絡済み" : contactBusy ? "送信中…" : "連絡する")
                            .font(.subheadline.weight(.black))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0, green: 232 / 255, blue: 122 / 255))
                    .foregroundStyle(Color(hex: 0x080810))
                    .disabled(contactBusy || contacted)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                    .background(.ultraThinMaterial)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct NightOutMetaRow: View {
    let post: VibePost

    var body: some View {
        let chips = nightOutChips
        if !chips.isEmpty {
            FlowLayout(spacing: 6) {
                ForEach(chips, id: \.self) { chip in
                    Text(chip)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.12)))
                }
            }
        }
    }

    private var nightOutChips: [String] {
        var out: [String] = []
        if let stop = post.stopNumber, stop >= 1 {
            out.append("今夜\(stop)軒目")
        }
        if let cups = post.drinkCups, cups >= 1 {
            out.append("トータル\(cups)杯")
        }
        if let drink = post.drinkName, !drink.isEmpty {
            out.append(drink)
        }
        if let party = post.partySize, party >= 1 {
            out.append("\(party)人で飲み中")
        }
        return out
    }
}

/// 簡易フローレイアウト
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: proposal, subviews: subviews)
        for (index, frame) in result.frames.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .unspecified)
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var frames: [CGRect] = []

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }

        return (CGSize(width: maxWidth, height: y + rowHeight), frames)
    }
}