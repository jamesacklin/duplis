@preconcurrency import AVFoundation
import Foundation

final class CameraService: NSObject {
    let session = AVCaptureSession()
    let photoOutput = AVCapturePhotoOutput()

    var onSessionStateChanged: ((CameraSessionState) -> Void)?
    var onControlStateChanged: ((CameraControlState) -> Void)?

    private let sessionQueue = DispatchQueue(label: "com.duplis.camera.session")
    private var isConfigured = false
    private var inFlightCaptureProcessors: [Int64: PhotoCaptureProcessor] = [:]
    private var notificationObservers: [NSObjectProtocol] = []
    private var videoRotationAngle: CGFloat = 90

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
            self.applyVideoRotationToPhotoOutput()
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
            applyVideoRotationToPhotoOutput()
            isConfigured = true
            sendControlState()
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

    private func applyVideoRotationToPhotoOutput() {
        guard let connection = photoOutput.connection(with: .video),
              connection.isVideoRotationAngleSupported(videoRotationAngle) else {
            return
        }
        connection.videoRotationAngle = videoRotationAngle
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
