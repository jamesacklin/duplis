import PhotosUI
import SwiftUI

struct CameraScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = CameraModel()
    @State private var selectedReference: PhotosPickerItem?

    var body: some View {
        ZStack {
            CameraPreview(session: model.service.session)
                .ignoresSafeArea()

            if let image = model.referenceImage, model.isReferenceVisible {
                ReferenceOverlayView(
                    image: image,
                    opacity: model.referenceOpacity,
                    onOpacityChanged: { model.setReferenceOpacity($0) },
                    onOpacityAdjustmentEnded: { model.finishOpacityAdjustment() }
                )
                .ignoresSafeArea()
            }

            if model.authorization != .authorized {
                permissionView
            } else if case let .unavailable(message) = model.sessionState {
                unavailableView(message)
            } else {
                cameraChrome
            }
        }
        .background(.black)
        .alert("Couldn’t Save Photo", isPresented: Binding(
            get: { model.captureErrorMessage != nil },
            set: { if !$0 { model.captureErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { model.captureErrorMessage = nil }
        } message: {
            Text(model.captureErrorMessage ?? "Unknown error")
        }
        .task { model.start() }
        .onChange(of: selectedReference) { _, newValue in
            Task { await model.loadReference(from: newValue) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.start()
            } else {
                model.stop()
            }
        }
    }

    private var cameraChrome: some View {
        VStack(spacing: 16) {
            HStack {
                Spacer()
                if model.referenceImage != nil {
                    Button(model.isReferenceVisible ? "Hide reference" : "Show reference") {
                        model.isReferenceVisible.toggle()
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.45), in: Capsule())
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)

            Spacer()

            if let text = model.opacityHUDText {
                OpacityHUD(text: text)
            }

            HStack(spacing: 22) {
                referencePicker

                Button { model.capturePhoto() } label: {
                    Circle()
                        .stroke(.white, lineWidth: 4)
                        .frame(width: 76, height: 76)
                        .overlay {
                            Circle()
                                .fill(.white)
                                .padding(6)
                                .scaleEffect(model.isCapturing ? 0.76 : 1)
                        }
                }
                .disabled(model.isCapturing)
                .accessibilityLabel(model.isCapturing ? "Capturing photo" : "Shutter")

                Button {
                    model.clearReference()
                    selectedReference = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.title3.weight(.semibold))
                        .frame(width: 54, height: 54)
                        .background(.black.opacity(0.45), in: Circle())
                }
                .opacity(model.referenceImage == nil ? 0 : 1)
                .disabled(model.referenceImage == nil)
                .accessibilityLabel("Clear reference photo")
            }
            .foregroundStyle(.white)
            .padding(.bottom, 32)
        }
    }

    private var referencePicker: some View {
        let thumbnail = model.recentCapture
        return PhotosPicker(selection: $selectedReference, matching: .images) {
            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 54, height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.8), lineWidth: 1))
            } else {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.title2)
                    .frame(width: 54, height: 54)
                    .background(.black.opacity(0.45), in: Circle())
            }
        }
        .accessibilityLabel("Choose reference photo")
    }

    private var permissionView: some View {
        ContentUnavailableView {
            Label("Camera Access Needed", systemImage: "camera.fill")
        } description: {
            Text("Allow camera access to frame and capture matching photos.")
        } actions: {
            Button("Allow Camera Access") { model.start() }
                .buttonStyle(.borderedProminent)
        }
        .foregroundStyle(.white)
        .tint(.white)
    }

    private func unavailableView(_ message: String) -> some View {
        ContentUnavailableView {
            Label("Camera Unavailable", systemImage: "camera.fill")
        } description: {
            Text(message)
        }
        .foregroundStyle(.white)
    }
}

#Preview {
    CameraScreen()
}
