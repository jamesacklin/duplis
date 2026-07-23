import Foundation
import PhotosUI
import SwiftUI
import UIKit

@MainActor
final class CameraModel: ObservableObject {
    @Published private(set) var authorization: CameraAuthorization
    @Published private(set) var sessionState: CameraSessionState = .idle
    @Published private(set) var referenceImage: UIImage?
    @Published private(set) var referenceOpacity: CGFloat = 0.5
    @Published var isReferenceVisible = true
    @Published private(set) var opacityHUDText: String?
    @Published private(set) var isCapturing = false
    @Published private(set) var recentCapture: UIImage?
    @Published var captureErrorMessage: String?
    @Published private(set) var cameraPosition: CameraPosition = .back
    @Published private(set) var zoomFactor: CGFloat = 1
    @Published private(set) var zoomHUDText: String?
    @Published var flashMode: CameraFlashMode = .off
    @Published var timer: CameraTimer = .off
    @Published var aspectRatio: CaptureAspectRatio = .fourThree {
        didSet { refreshAlignmentConfiguration() }
    }
    @Published private(set) var focusIndicatorPoint: CGPoint?
    @Published private(set) var hasFlash = false
    @Published private(set) var isAlignmentModeEnabled = false
    @Published private(set) var alignmentGuidance: FrameAlignmentGuidance = .inactive

    let service = CameraService()
    private let photoLibraryService = PhotoLibraryService()
    private var pinchStartZoomFactor: CGFloat = 1
    private var minimumZoomFactor: CGFloat = 1
    private var maximumZoomFactor: CGFloat = 1
    private var timerTask: Task<Void, Never>?
    @Published private(set) var timerCountdown: Int?

    init() {
        authorization = service.authorization
        service.onSessionStateChanged = { [weak self] state in
            self?.sessionState = state
        }
        service.onControlStateChanged = { [weak self] state in
            self?.apply(state)
        }
        service.onAlignmentGuidanceChanged = { [weak self] guidance in
            self?.apply(guidance)
        }
    }

    func start() {
        authorization = service.authorization
        switch authorization {
        case .authorized:
            service.start()
        case .notDetermined:
            service.requestAuthorization { [weak self] authorization in
                self?.authorization = authorization
                if authorization == .authorized {
                    self?.service.start()
                }
            }
        case .denied, .restricted:
            break
        }
    }

    func stop() {
        service.stop()
    }

    func loadReference(from item: PhotosPickerItem?) async {
        guard let item else { return }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                return
            }
            setReferenceImage(image)
        } catch {
            sessionState = .unavailable("The selected reference photo could not be loaded.")
        }
    }

    func setReferenceImage(_ image: UIImage) {
        referenceImage = image.normalizedOrientation()
        referenceOpacity = 0.5
        isReferenceVisible = true
        refreshAlignmentConfiguration()
    }

    func clearReference() {
        referenceImage = nil
        opacityHUDText = nil
        refreshAlignmentConfiguration()
    }

    func setReferenceOpacity(_ opacity: CGFloat, showsHUD: Bool = true) {
        referenceOpacity = Self.clampedOpacity(opacity)
        opacityHUDText = showsHUD ? "Opacity \(Int((referenceOpacity * 100).rounded()))%" : nil
    }

    func finishOpacityAdjustment() {
        opacityHUDText = nil
        UISelectionFeedbackGenerator().selectionChanged()
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(
                notification: .announcement,
                argument: "Reference opacity \(Int((referenceOpacity * 100).rounded())) percent"
            )
        }
    }

    func adjustReferenceOpacity(by amount: CGFloat) {
        setReferenceOpacity(referenceOpacity + amount, showsHUD: false)
        UIAccessibility.post(
            notification: .announcement,
            argument: "Reference opacity \(Int((referenceOpacity * 100).rounded())) percent"
        )
    }

    func triggerShutter() {
        guard !isCapturing, timerCountdown == nil else { return }
        guard timer != .off else {
            capturePhoto()
            return
        }

        timerTask?.cancel()
        let duration = timer.rawValue
        timerTask = Task { [weak self] in
            guard let self else { return }
            for remaining in stride(from: duration, through: 1, by: -1) {
                guard !Task.isCancelled else { return }
                self.timerCountdown = remaining
                try? await Task.sleep(for: .seconds(1))
            }
            guard !Task.isCancelled else { return }
            self.timerCountdown = nil
            self.capturePhoto()
        }
    }

    func cancelTimer() {
        timerTask?.cancel()
        timerTask = nil
        timerCountdown = nil
    }

    func capturePhoto() {
        guard !isCapturing else { return }
        isCapturing = true
        captureErrorMessage = nil
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        service.capturePhoto(flashMode: hasFlash ? flashMode : .off) { [weak self] result in
            guard let self else { return }
            switch result {
            case let .success(data):
                let outputData = AspectCropper.croppedPhotoData(data, to: self.aspectRatio)
                self.photoLibraryService.savePhotoData(outputData) { [weak self] saveResult in
                    guard let self else { return }
                    self.isCapturing = false
                    switch saveResult {
                    case .success:
                        self.recentCapture = UIImage(data: outputData)
                    case let .failure(error):
                        self.captureErrorMessage = error.localizedDescription
                    }
                }
            case let .failure(error):
                self.isCapturing = false
                self.captureErrorMessage = error.localizedDescription
            }
        }
    }

    func switchCamera() {
        cancelTimer()
        if isAlignmentModeEnabled {
            alignmentGuidance = referenceImage == nil ? .needsReference : .analyzing
        }
        service.switchCamera()
    }

    func toggleAlignmentMode() {
        isAlignmentModeEnabled.toggle()
        refreshAlignmentConfiguration()
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func handlePinch(scale: CGFloat, state: UIGestureRecognizer.State) {
        if state == .began {
            pinchStartZoomFactor = zoomFactor
        }
        if state == .began || state == .changed {
            let requestedZoom = min(
                max(pinchStartZoomFactor * scale, minimumZoomFactor),
                maximumZoomFactor
            )
            zoomHUDText = Self.formattedZoomFactor(requestedZoom)
            service.setZoomFactor(requestedZoom)
        } else if state == .ended || state == .cancelled || state == .failed {
            zoomHUDText = nil
        }
    }

    func setVideoRotationAngle(_ angle: CGFloat) {
        service.setVideoRotationAngle(angle)
    }

    func focus(at devicePoint: CGPoint, displayPoint: CGPoint) {
        focusIndicatorPoint = displayPoint
        service.focusAndExpose(at: devicePoint)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            self?.focusIndicatorPoint = nil
        }
    }

    private func apply(_ state: CameraControlState) {
        cameraPosition = state.position
        zoomFactor = state.zoomFactor
        minimumZoomFactor = state.minimumZoomFactor
        maximumZoomFactor = state.maximumZoomFactor
        hasFlash = state.hasFlash
        if !state.hasFlash { flashMode = .off }
    }

    private func apply(_ guidance: FrameAlignmentGuidance) {
        let wasAligned = alignmentGuidance.phase == .aligned
        alignmentGuidance = guidance
        if guidance.phase == .aligned, !wasAligned {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            if UIAccessibility.isVoiceOverRunning {
                UIAccessibility.post(notification: .announcement, argument: guidance.instruction)
            }
        }
    }

    private func refreshAlignmentConfiguration() {
        if !isAlignmentModeEnabled {
            alignmentGuidance = .inactive
        } else if referenceImage == nil {
            alignmentGuidance = .needsReference
        } else {
            alignmentGuidance = .analyzing
        }

        service.setAlignmentConfiguration(
            isEnabled: isAlignmentModeEnabled,
            referenceImage: referenceImage?.cgImage,
            captureAspectRatio: aspectRatio.ratio
        )
    }

    nonisolated static func clampedOpacity(_ opacity: CGFloat) -> CGFloat {
        min(max(opacity, 0.1), 0.9)
    }

    nonisolated static func formattedZoomFactor(_ factor: CGFloat) -> String {
        if abs(factor.rounded() - factor) < 0.05 {
            return String(format: "%.0fx", factor)
        }
        return String(format: "%.1fx", factor)
    }
}
