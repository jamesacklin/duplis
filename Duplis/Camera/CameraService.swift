@preconcurrency import AVFoundation
import Foundation

final class CameraService: NSObject {
    let session = AVCaptureSession()
    let photoOutput = AVCapturePhotoOutput()

    var onSessionStateChanged: ((CameraSessionState) -> Void)?

    private let sessionQueue = DispatchQueue(label: "com.duplis.camera.session")
    private var isConfigured = false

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
}

