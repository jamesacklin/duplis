import SwiftUI
import UIKit

struct ReferenceOverlayView: View {
    let image: UIImage
    let opacity: CGFloat
    let onOpacityChanged: (CGFloat) -> Void
    let onOpacityAdjustmentEnded: () -> Void

    @State private var gestureStartOpacity: CGFloat?

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .opacity(opacity)
            .accessibilityLabel("Reference photo")
            .accessibilityHint("Swipe up to increase its opacity or down to decrease it.")
            .simultaneousGesture(opacityGesture)
    }

    private var opacityGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard abs(value.translation.height) > abs(value.translation.width) else { return }
                if gestureStartOpacity == nil {
                    gestureStartOpacity = opacity
                }
                guard let gestureStartOpacity else { return }
                onOpacityChanged(gestureStartOpacity - value.translation.height / 300)
            }
            .onEnded { _ in
                gestureStartOpacity = nil
                onOpacityAdjustmentEnded()
            }
    }
}

