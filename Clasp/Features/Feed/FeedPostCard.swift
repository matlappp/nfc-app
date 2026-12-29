import SwiftUI

/// One post in the feed, drawn as a mosaic card.
struct FeedPostCard: View {
    let post: FeedPost
    var hasGivenKudos = false
    var onKudos: () -> Void = {}
    /// Set for your own posts.
    var onEdit: (() -> Void)?

    var body: some View {
        MosaicPostCard(
            authorName: post.isMine ? String(localized: "You") : post.authorName,
            startedAt: post.startedAt,
            duration: post.duration,
            category: post.category,
            caption: MosaicCaption.text(title: post.title, note: post.note),
            photo: post.photo,
            kudos: post.kudos + (hasGivenKudos ? 1 : 0),
            kudosGiven: hasGivenKudos,
            onKudos: post.isMine ? nil : onKudos,
            onEdit: onEdit,
            joinedFriendName: post.joinedFriendName
        )
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 16) {
            FeedPostCard(post: FeedPost(
                id: UUID(), authorName: "Maya Chen", isMine: false, startedAt: .now.addingTimeInterval(-18_000),
                duration: 7_800, category: .study, title: "Calculus problem set 6",
                note: "All 14 problems done. Integration by parts finally clicked.", kudos: 12
            ), hasGivenKudos: true)
            FeedPostCard(post: FeedPost(
                id: UUID(), authorName: "You", isMine: true, startedAt: .now.addingTimeInterval(-90_000),
                duration: 3_300, category: .workout, title: "Long run, no phone", kudos: 0, joinedFriendName: "Sam Okafor"
            ), onEdit: {})
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 24)
    }
}
