@preconcurrency import AVFoundation
import CoreImage
import Foundation
@preconcurrency import Vision

final class CameraService: NSObject {
    let session = AVCaptureSession()
    let photoOutput = AVCapturePhotoOutput()

    var onSessionStateChanged: ((CameraSessionState) -> Void)?
    var onControlStateChanged: ((CameraControlState) -> Void)?
    var onAlignmentGuidanceChanged: ((FrameAlignmentGuidance) -> Void)?

    private let sessionQueue = DispatchQueue(label: "com.duplis.camera.session")
    private let alignmentQueue = DispatchQueue(
        label: "com.duplis.camera.alignment",
        qos: .userInitiated
    )
    private let videoOutput = AVCaptureVideoDataOutput()
    private let alignmentAnalyzer = FrameAlignmentAnalyzer()
    private var isConfigured = false
    private var isVideoOutputConfigured = false
    private var inFlightCaptureProcessors: [Int64: PhotoCaptureProcessor] = [:]
    private var notificationObservers: [NSObjectProtocol] = []
    private var videoRotationAngle: CGFloat = 90
    private var isAlignmentEnabled = false
    private var alignmentReferenceImage: CGImage?
    private var alignmentCaptureAspectRatio: CGFloat = 4 / 3

    override init() {
        super.init()
        let notificationCenter = NotificationCenter.default
        notificationObservers = [
            notificationCenter.addObserver(
                forName: AVCaptureSession.wasInterruptedNotification,
                object: session,
                queue: nil
            ) { [weak self] _ in
                self?.sessionQueue.async { self?.send(.idle) }
            },
            notificationCenter.addObserver(
                forName: AVCaptureSession.interruptionEndedNotification,
                object: session,
                queue: nil
            ) { [weak self] _ in
                self?.resumeAfterInterruption()
            },
            notificationCenter.addObserver(
                forName: AVCaptureSession.runtimeErrorNotification,
                object: session,
                queue: nil
            ) { [weak self] notification in
                self?.handleRuntimeError(notification)
            }
        ]
    }

    deinit {
        notificationObservers.forEach(NotificationCenter.default.removeObserver)
    }

    var authorization: CameraAuthorization {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .authorized
        case .notDetermined: .notDetermined
        case .denied: .denied
        case .restricted: .restricted
        @unknown default: .denied
        }
    }

    func requestAuthorization(_ completion: @escaping (CameraAuthorization) -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { _ in
            DispatchQueue.main.async {
                completion(self.authorization)
            }
        }
    }

    func start() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            guard self.authorization == .authorized else { return }

            if !self.isConfigured {
                self.send(.configuring)
                self.configureSession()
            }

            guard self.isConfigured else { return }
            if !self.session.isRunning {
                self.session.startRunning()
            }
            self.send(.running)
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
            self.send(.idle)
        }
    }

    func capturePhoto(
        flashMode: CameraFlashMode = .off,
        completion: @escaping (Result<Data, Error>) -> Void
    ) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            guard self.isConfigured else {
                self.deliverCaptureResult(.failure(CameraCaptureError.missingPhotoData), completion: completion)
                return
            }

            let settings: AVCapturePhotoSettings
            if self.photoOutput.availablePhotoCodecTypes.contains(.hevc) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
            } else {
                settings = AVCapturePhotoSettings()
            }
            settings.photoQualityPrioritization = .quality
            let requestedFlash: AVCaptureDevice.FlashMode
            switch flashMode {
            case .off: requestedFlash = .off
            case .auto: requestedFlash = .auto
            case .on: requestedFlash = .on
            }
            if self.photoOutput.supportedFlashModes.contains(requestedFlash) {
                settings.flashMode = requestedFlash
            }

            let processor = PhotoCaptureProcessor { [weak self] result in
                self?.sessionQueue.async {
                    self?.inFlightCaptureProcessors.removeValue(forKey: settings.uniqueID)
                    self?.deliverCaptureResult(result, completion: completion)
                }
            }
            self.inFlightCaptureProcessors[settings.uniqueID] = processor
            self.photoOutput.capturePhoto(with: settings, delegate: processor)
        }
    }

    func switchCamera() {
        sessionQueue.async { [weak self] in
            guard let self, let currentInput = self.activeInput else { return }
            let nextPosition: AVCaptureDevice.Position = currentInput.device.position == .back ? .front : .back
            guard let nextDevice = self.preferredCamera(for: nextPosition) else {
                return
            }

            do {
                let nextInput = try AVCaptureDeviceInput(device: nextDevice)
                self.session.beginConfiguration()
                self.session.removeInput(currentInput)
                if self.session.canAddInput(nextInput) {
                    self.session.addInput(nextInput)
                    self.resetZoomToWideAngle(on: nextDevice)
                    self.applyVideoRotationToOutputs()
                } else {
                    self.session.addInput(currentInput)
                }
                self.session.commitConfiguration()
                self.sendControlState()
            } catch {
                self.send(.unavailable(error.localizedDescription))
            }
        }
    }

    func setZoomFactor(_ requestedFactor: CGFloat) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.activeInput?.device else { return }
            do {
                try device.lockForConfiguration()
                let zoomScale = self.userZoomScale(for: device)
                let deviceZoomFactor = requestedFactor * zoomScale
                device.videoZoomFactor = min(
                    max(deviceZoomFactor, device.minAvailableVideoZoomFactor),
                    device.maxAvailableVideoZoomFactor
                )
                device.unlockForConfiguration()
                self.sendControlState()
            } catch {
                self.send(.unavailable(error.localizedDescription))
            }
        }
    }

    func focusAndExpose(at point: CGPoint) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.activeInput?.device else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = point
                    device.focusMode = device.isFocusModeSupported(.continuousAutoFocus) ? .continuousAutoFocus : .autoFocus
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = point
                    device.exposureMode = device.isExposureModeSupported(.continuousAutoExposure) ? .continuousAutoExposure : .autoExpose
                }
                device.unlockForConfiguration()
            } catch {
                self.send(.unavailable(error.localizedDescription))
            }
        }
    }

    func setVideoRotationAngle(_ angle: CGFloat) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.videoRotationAngle = angle
            self.applyVideoRotationToOutputs()
            self.refreshAlignmentConfiguration()
        }
    }

    func setAlignmentConfiguration(
        isEnabled: Bool,
        referenceImage: CGImage?,
        captureAspectRatio: CGFloat
    ) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.isAlignmentEnabled = isEnabled
            self.alignmentReferenceImage = referenceImage
            self.alignmentCaptureAspectRatio = captureAspectRatio
            self.refreshAlignmentConfiguration()
        }
    }

    private func configureSession() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .photo

        guard let camera = preferredCamera(for: .back) else {
            send(.unavailable("This device does not have a rear camera available."))
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: camera)
            guard session.canAddInput(input) else {
                send(.unavailable("The camera input could not be configured."))
                return
            }
            session.addInput(input)
            resetZoomToWideAngle(on: camera)

            guard session.canAddOutput(photoOutput) else {
                send(.unavailable("Photo capture is unavailable on this device."))
                return
            }
            session.addOutput(photoOutput)
            photoOutput.maxPhotoQualityPrioritization = .quality

            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
            ]
            videoOutput.setSampleBufferDelegate(self, queue: alignmentQueue)
            if session.canAddOutput(videoOutput) {
                session.addOutput(videoOutput)
                isVideoOutputConfigured = true
            }

            applyVideoRotationToOutputs()
            isConfigured = true
            sendControlState()
            refreshAlignmentConfiguration()
        } catch {
            send(.unavailable(error.localizedDescription))
        }
    }

    private func send(_ state: CameraSessionState) {
        DispatchQueue.main.async { [weak self] in
            self?.onSessionStateChanged?(state)
        }
    }

    private func resumeAfterInterruption() {
        sessionQueue.async { [weak self] in
            guard let self, self.isConfigured else { return }
            if !self.session.isRunning {
                self.session.startRunning()
            }
            self.send(.running)
        }
    }

    private func handleRuntimeError(_ notification: Notification) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            let error = notification.userInfo?[AVCaptureSessionErrorKey] as? AVError
            if error?.code == .mediaServicesWereReset, self.isConfigured {
                if !self.session.isRunning {
                    self.session.startRunning()
                }
                self.send(.running)
            } else {
                self.send(.unavailable(error?.localizedDescription ?? "The camera stopped unexpectedly."))
            }
        }
    }

    private var activeInput: AVCaptureDeviceInput? {
        session.inputs.compactMap { $0 as? AVCaptureDeviceInput }.first
    }

    private func sendControlState() {
        guard let device = activeInput?.device else { return }
        let position: CameraPosition = device.position == .front ? .front : .back
        let zoomScale = userZoomScale(for: device)
        let state = CameraControlState(
            position: position,
            zoomFactor: device.videoZoomFactor / zoomScale,
            minimumZoomFactor: device.minAvailableVideoZoomFactor / zoomScale,
            maximumZoomFactor: device.maxAvailableVideoZoomFactor / zoomScale,
            hasFlash: device.hasFlash && !photoOutput.supportedFlashModes.isEmpty
        )
        DispatchQueue.main.async { [weak self] in
            self?.onControlStateChanged?(state)
        }
    }

    private func applyVideoRotationToOutputs() {
        let outputs: [AVCaptureOutput] = [photoOutput, videoOutput]
        for output in outputs {
            guard let connection = output.connection(with: .video),
                  connection.isVideoRotationAngleSupported(videoRotationAngle) else {
                continue
            }
            connection.videoRotationAngle = videoRotationAngle
        }
    }

    private func refreshAlignmentConfiguration() {
        let guidance: FrameAlignmentGuidance
        if !isAlignmentEnabled {
            guidance = .inactive
        } else if alignmentReferenceImage == nil {
            guidance = .needsReference
        } else if !isVideoOutputConfigured {
            guidance = .unavailable
        } else {
            guidance = .analyzing
        }

        let isEnabled = isAlignmentEnabled && isVideoOutputConfigured
        let referenceImage = alignmentReferenceImage
        let stageAspectRatio = currentStageAspectRatio
        alignmentQueue.async { [weak self] in
            guard let self else { return }
            self.alignmentAnalyzer.configure(
                isEnabled: isEnabled,
                referenceImage: referenceImage,
                stageAspectRatio: stageAspectRatio
            )
            self.sendAlignmentGuidance(guidance)
        }
    }

    private var currentStageAspectRatio: CGFloat {
        let isPortrait = videoRotationAngle == 90 || videoRotationAngle == 270
        return isPortrait ? 1 / alignmentCaptureAspectRatio : alignmentCaptureAspectRatio
    }

    private func sendAlignmentGuidance(_ guidance: FrameAlignmentGuidance) {
        DispatchQueue.main.async { [weak self] in
            self?.onAlignmentGuidanceChanged?(guidance)
        }
    }

    private func preferredCamera(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let deviceTypes: [AVCaptureDevice.DeviceType]
        if position == .back {
            deviceTypes = [
                .builtInTripleCamera,
                .builtInDualWideCamera,
                .builtInDualCamera,
                .builtInWideAngleCamera
            ]
        } else {
            deviceTypes = [.builtInWideAngleCamera]
        }

        return deviceTypes.lazy.compactMap {
            AVCaptureDevice.default($0, for: .video, position: position)
        }.first
    }

    private func userZoomScale(for device: AVCaptureDevice) -> CGFloat {
        guard device.position == .back,
              device.constituentDevices.contains(where: { $0.deviceType == .builtInUltraWideCamera }),
              let wideAngleFactor = device.virtualDeviceSwitchOverVideoZoomFactors.first else {
            return 1
        }
        return max(CGFloat(truncating: wideAngleFactor), 1)
    }

    private func resetZoomToWideAngle(on device: AVCaptureDevice) {
        do {
            try device.lockForConfiguration()
            let wideAngleFactor = userZoomScale(for: device)
            device.videoZoomFactor = min(
                max(wideAngleFactor, device.minAvailableVideoZoomFactor),
                device.maxAvailableVideoZoomFactor
            )
            device.unlockForConfiguration()
        } catch {
            send(.unavailable(error.localizedDescription))
        }
    }

    private func deliverCaptureResult(
        _ result: Result<Data, Error>,
        completion: @escaping (Result<Data, Error>) -> Void
    ) {
        DispatchQueue.main.async {
            completion(result)
        }
    }
}

extension CameraService: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard output === videoOutput,
              let guidance = alignmentAnalyzer.analyze(sampleBuffer: sampleBuffer) else {
            return
        }
        sendAlignmentGuidance(guidance)
    }
}

private final class FrameAlignmentAnalyzer {
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var isEnabled = false
    private var preparedReference: CGImage?
    private var stageAspectRatio: CGFloat = 3 / 4
    private var lastAnalysisTime = CMTime.invalid
    private var smoothedTranslation: CGPoint?
    private var smoothedScale: CGFloat?
    private var smoothedRotation: CGFloat?

    func configure(
        isEnabled: Bool,
        referenceImage: CGImage?,
        stageAspectRatio: CGFloat
    ) {
        self.isEnabled = isEnabled
        self.stageAspectRatio = stageAspectRatio
        lastAnalysisTime = .invalid
        smoothedTranslation = nil
        smoothedScale = nil
        smoothedRotation = nil

        guard isEnabled, let referenceImage else {
            preparedReference = nil
            return
        }
        preparedReference = prepare(CIImage(cgImage: referenceImage))
    }

    func analyze(sampleBuffer: CMSampleBuffer) -> FrameAlignmentGuidance? {
        guard isEnabled, let preparedReference else { return nil }

        let timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        if lastAnalysisTime.isValid,
           CMTimeGetSeconds(timestamp - lastAnalysisTime) < 0.32 {
            return nil
        }
        lastAnalysisTime = timestamp

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer),
              let currentImage = prepare(CIImage(cvPixelBuffer: pixelBuffer)) else {
            return .searching
        }

        do {
            if let result = try homographicAlignment(
                currentImage: currentImage,
                referenceImage: preparedReference
            ) {
                return smoothedGuidance(
                    translation: result.translation,
                    imageSize: CGSize(width: currentImage.width, height: currentImage.height),
                    scale: result.scale,
                    rotationDegrees: result.rotationDegrees,
                    confidence: result.confidence
                )
            }

            if let result = try translationalAlignment(
                currentImage: currentImage,
                referenceImage: preparedReference
            ) {
                return smoothedGuidance(
                    translation: result.translation,
                    imageSize: CGSize(width: currentImage.width, height: currentImage.height),
                    scale: 1,
                    rotationDegrees: 0,
                    confidence: result.confidence
                )
            }
        } catch {
            return .searching
        }

        return .searching
    }

    private func prepare(_ image: CIImage) -> CGImage? {
        let targetLongEdge: CGFloat = 384
        let targetSize: CGSize
        if stageAspectRatio >= 1 {
            targetSize = CGSize(
                width: targetLongEdge,
                height: max((targetLongEdge / stageAspectRatio).rounded(), 1)
            )
        } else {
            targetSize = CGSize(
                width: max((targetLongEdge * stageAspectRatio).rounded(), 1),
                height: targetLongEdge
            )
        }
        let resolvedAspectRatio = targetSize.width / targetSize.height

        let sourceExtent = image.extent
        let sourceAspectRatio = sourceExtent.width / sourceExtent.height
        let cropRect: CGRect
        if sourceAspectRatio > resolvedAspectRatio {
            let width = sourceExtent.height * resolvedAspectRatio
            cropRect = CGRect(
                x: sourceExtent.midX - width / 2,
                y: sourceExtent.minY,
                width: width,
                height: sourceExtent.height
            )
        } else {
            let height = sourceExtent.width / resolvedAspectRatio
            cropRect = CGRect(
                x: sourceExtent.minX,
                y: sourceExtent.midY - height / 2,
                width: sourceExtent.width,
                height: height
            )
        }

        let cropped = image
            .cropped(to: cropRect)
            .transformed(
                by: CGAffineTransform(
                    translationX: -cropRect.minX,
                    y: -cropRect.minY
                )
            )
        let scale = targetSize.width / cropRect.width
        let scaled = cropped.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        return context.createCGImage(
            scaled,
            from: CGRect(origin: .zero, size: targetSize)
        )
    }

    private func homographicAlignment(
        currentImage: CGImage,
        referenceImage: CGImage
    ) throws -> (
        translation: CGPoint,
        scale: CGFloat,
        rotationDegrees: CGFloat,
        confidence: Float
    )? {
        let request = VNHomographicImageRegistrationRequest(
            targetedCGImage: currentImage,
            options: [:]
        )
        let handler = VNImageRequestHandler(cgImage: referenceImage, options: [:])
        try handler.perform([request])
        guard let observation = request.results?.first else { return nil }

        let transform = observation.warpTransform
        let firstColumn = transform.columns.0
        let secondColumn = transform.columns.1
        let translationColumn = transform.columns.2
        let scaleX = hypot(CGFloat(firstColumn.x), CGFloat(firstColumn.y))
        let scaleY = hypot(CGFloat(secondColumn.x), CGFloat(secondColumn.y))
        let rotation = atan2(CGFloat(firstColumn.y), CGFloat(firstColumn.x)) * 180 / .pi

        return (
            CGPoint(
                x: CGFloat(translationColumn.x),
                y: CGFloat(translationColumn.y)
            ),
            (scaleX + scaleY) / 2,
            rotation,
            observation.confidence
        )
    }

    private func translationalAlignment(
        currentImage: CGImage,
        referenceImage: CGImage
    ) throws -> (translation: CGPoint, confidence: Float)? {
        let request = VNTranslationalImageRegistrationRequest(
            targetedCGImage: currentImage,
            options: [:]
        )
        let handler = VNImageRequestHandler(cgImage: referenceImage, options: [:])
        try handler.perform([request])
        guard let observation = request.results?.first else { return nil }
        return (
            CGPoint(
                x: observation.alignmentTransform.tx,
                y: observation.alignmentTransform.ty
            ),
            observation.confidence
        )
    }

    private func smoothedGuidance(
        translation: CGPoint,
        imageSize: CGSize,
        scale: CGFloat,
        rotationDegrees: CGFloat,
        confidence: Float
    ) -> FrameAlignmentGuidance {
        let alpha: CGFloat = 0.38
        let resolvedTranslation = CGPoint(
            x: interpolate(smoothedTranslation?.x, translation.x, alpha: alpha),
            y: interpolate(smoothedTranslation?.y, translation.y, alpha: alpha)
        )
        let resolvedScale = interpolate(smoothedScale, scale, alpha: alpha)
        let resolvedRotation = interpolate(smoothedRotation, rotationDegrees, alpha: alpha)
        smoothedTranslation = resolvedTranslation
        smoothedScale = resolvedScale
        smoothedRotation = resolvedRotation

        return FrameAlignmentGuidance.evaluate(
            translation: resolvedTranslation,
            imageSize: imageSize,
            scale: resolvedScale,
            rotationDegrees: resolvedRotation,
            confidence: confidence
        )
    }

    private func interpolate(_ previous: CGFloat?, _ next: CGFloat, alpha: CGFloat) -> CGFloat {
        guard let previous else { return next }
        return previous + (next - previous) * alpha
    }
}
