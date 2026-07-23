@preconcurrency import AVFoundation
import Foundation

final class CameraService: NSObject {
    let session = AVCaptureSession()
    let photoOutput = AVCapturePhotoOutput()

    var onSessionStateChanged: ((CameraSessionState) -> Void)?

    private let sessionQueue = DispatchQueue(label: "com.duplis.camera.session")
    private var isConfigured = false
    private var inFlightCaptureProcessors: [Int64: PhotoCaptureProcessor] = [:]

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
        flashMode: AVCaptureDevice.FlashMode = .off,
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
            if self.photoOutput.supportedFlashModes.contains(flashMode) {
                settings.flashMode = flashMode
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

    private func configureSession() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .photo

        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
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

            guard session.canAddOutput(photoOutput) else {
                send(.unavailable("Photo capture is unavailable on this device."))
                return
            }
            session.addOutput(photoOutput)
            photoOutput.maxPhotoQualityPrioritization = .quality
            isConfigured = true
        } catch {
            send(.unavailable(error.localizedDescription))
        }
    }

    private func send(_ state: CameraSessionState) {
        DispatchQueue.main.async { [weak self] in
            self?.onSessionStateChanged?(state)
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
