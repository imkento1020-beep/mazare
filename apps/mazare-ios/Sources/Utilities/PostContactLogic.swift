import Foundation

enum PostContactLogic {
    /// Web `isPostOpenForContact` と同じ
    static func isOpenForContact(post: VibePost) -> Bool {
        if post.mazaruMode == "mazaranai" { return false }
        if post.authorMergeAttitude == "closed" { return false }
        if post.mazaruMode == "mazaru" || post.authorMergeAttitude == "open" {
            return true
        }
        if let details = post.mazaruDetails {
            return !MergeContextLogic.detailRows(details: details).isEmpty
        }
        return post.authorMergeAttitude == "open"
    }
}