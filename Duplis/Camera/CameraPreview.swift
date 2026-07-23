import AVFoundation
import SwiftUI
import UIKit

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    let onFocusRequested: (CGPoint, CGPoint) -> Void
    let onPinch: (CGFloat, UIGestureRecognizer.State) -> Void
    let onRotationAngleChanged: (CGFloat) -> Void

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.onFocusRequested = onFocusRequested
        view.onPinch = onPinch
        view.onRotationAngleChanged = onRotationAngleChanged
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
        uiView.onFocusRequested = onFocusRequested
        uiView.onPinch = onPinch
        uiView.onRotationAngleChanged = onRotationAngleChanged
    }
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    var previewLayer: AVCaptureVideoPreviewLayer {
        guard let layer = layer as? AVCaptureVideoPreviewLayer else {
            fatalError("PreviewView must be backed by AVCaptureVideoPreviewLayer")
        }
        return layer
    }

    var onFocusRequested: ((CGPoint, CGPoint) -> Void)?
    var onPinch: ((CGFloat, UIGestureRecognizer.State) -> Void)?
    var onRotationAngleChanged: ((CGFloat) -> Void)?
    private var appliedRotationAngle: CGFloat?

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureGestures()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureGestures()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateVideoRotation()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updateVideoRotation()
    }

    private func configureGestures() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        addGestureRecognizer(tap)
        addGestureRecognizer(pinch)
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        let layerPoint = recognizer.location(in: self)
        let devicePoint = previewLayer.captureDevicePointConverted(fromLayerPoint: layerPoint)
        onFocusRequested?(devicePoint, layerPoint)
    }

    @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
        onPinch?(recognizer.scale, recognizer.state)
    }

    private func updateVideoRotation() {
        let angle: CGFloat
        switch window?.windowScene?.interfaceOrientation {
        case .landscapeLeft:
            angle = 180
        case .landscapeRight:
            angle = 0
        case .portraitUpsideDown:
            angle = 270
        default:
            angle = 90
        }

        guard appliedRotationAngle != angle else { return }
        appliedRotationAngle = angle

        if let connection = previewLayer.connection,
           connection.isVideoRotationAngleSupported(angle) {
            connection.videoRotationAngle = angle
        }
        onRotationAngleChanged?(angle)
    }
}
