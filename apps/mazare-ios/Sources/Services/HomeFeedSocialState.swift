import Foundation

@MainActor
final class HomeFeedSocialState: ObservableObject {
    @Published var contactCounts: [String: Int] = [:]
    @Published var contactedAuthorIds: Set<String> = []

    func refresh(posts: [VibePost], userId: String?) async {
        let ids = posts.map(\.id)
        contactCounts = await ContactRepository.shared.fetchContactCounts(postIds: ids)
        if let userId {
            contactedAuthorIds = await ContactRepository.shared.fetchContactedAuthorIds(userId: userId)
        } else {
            contactedAuthorIds = []
        }
    }

    func markContacted(authorId: String, postId: String) {
        contactedAuthorIds.insert(authorId)
        contactCounts[postId, default: 0] += 1
    }
}