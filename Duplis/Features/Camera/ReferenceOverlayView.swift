import SwiftUI
import UIKit

enum ReferenceOverlayLayout {
    static func frame(imageSize: CGSize, stageSize: CGSize) -> CGRect {
        guard imageSize.width > 0,
              imageSize.height > 0,
              stageSize.width > 0,
              stageSize.height > 0 else {
            return .zero
        }

        let renderedSize: CGSize
        if imageSize.width <= stageSize.width, imageSize.height <= stageSize.height {
            renderedSize = imageSize
        } else {
            let scale = max(
                stageSize.width / imageSize.width,
                stageSize.height / imageSize.height
            )
            renderedSize = CGSize(
                width: imageSize.width * scale,
                height: imageSize.height * scale
            )
        }

        return CGRect(
            x: (stageSize.width - renderedSize.width) / 2,
            y: (stageSize.height - renderedSize.height) / 2,
            width: renderedSize.width,
            height: renderedSize.height
        )
    }
}

struct ReferenceOverlayView: View {
    let image: UIImage
    let opacity: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let frame = ReferenceOverlayLayout.frame(
                imageSize: image.size,
                stageSize: proxy.size
            )

            Image(uiImage: image)
                .resizable()
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
        }
        .clipped()
        .opacity(opacity)
        .accessibilityLabel("Reference photo")
        .accessibilityHint("Swipe up to increase its opacity or down to decrease it.")
        .allowsHitTesting(false)
    }
}
