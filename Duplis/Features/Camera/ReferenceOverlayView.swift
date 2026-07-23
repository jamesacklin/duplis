import SwiftUI
import UIKit

struct ReferenceOverlayView: View {
    let image: UIImage
    let opacity: CGFloat

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .opacity(opacity)
            .accessibilityLabel("Reference photo")
            .accessibilityHint("Swipe up to increase its opacity or down to decrease it.")
            .allowsHitTesting(false)
    }
}
