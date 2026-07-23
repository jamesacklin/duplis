import UIKit

enum AspectCropper {
    static func croppedPhotoData(_ data: Data, to aspectRatio: CaptureAspectRatio) -> Data {
        guard aspectRatio != .fourThree,
              let original = UIImage(data: data)?.normalizedOrientation() else {
            return data
        }

        let sourceSize = original.size
        let sourceRatio = sourceSize.width / sourceSize.height
        let targetSize: CGSize
        if sourceRatio > aspectRatio.ratio {
            targetSize = CGSize(width: sourceSize.height * aspectRatio.ratio, height: sourceSize.height)
        } else {
            targetSize = CGSize(width: sourceSize.width, height: sourceSize.width / aspectRatio.ratio)
        }

        let origin = CGPoint(
            x: (sourceSize.width - targetSize.width) / 2,
            y: (sourceSize.height - targetSize.height) / 2
        )
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let image = renderer.image { _ in
            original.draw(at: CGPoint(x: -origin.x, y: -origin.y))
        }
        return image.jpegData(compressionQuality: 0.96) ?? data
    }
}
