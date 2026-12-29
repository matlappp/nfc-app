import SwiftUI

/// A post's photo, filling a rounded 4:3 frame. Decodes off the main thread.
struct PostPhoto: View {
    let data: Data
    /// Decode size. The feed uses less than the full saved photo.
    var maxPixelSize = 1200

    @State private var image: CGImage?

    var body: some View {
        Color.fillSubtle
            .aspectRatio(4 / 3, contentMode: .fit)
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipShape(.rect(cornerRadius: Radius.m, style: .continuous))
            .animation(.easeOut(duration: 0.2), value: image != nil)
            .task(id: data) {
                image = await PhotoProcessing.image(from: data, maxPixelSize: maxPixelSize)
            }
            .accessibilityElement()
            .accessibilityLabel("Photo")
            .accessibilityAddTraits(.isImage)
    }
}
