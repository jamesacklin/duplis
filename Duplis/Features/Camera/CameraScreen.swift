import PhotosUI
import SwiftUI
import UIKit

struct CameraScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = CameraModel()
    @StateObject private var settings = AppSettings()
    @State private var selectedReference: PhotosPickerItem?
    @State private var overlayGestureStartOpacity: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                CameraPreview(
                    session: model.service.session,
                    onFocusRequested: { devicePoint, displayPoint in
                        model.focus(at: devicePoint, displayPoint: displayPoint)
                    },
                    onPinch: { scale, state in
                        model.handlePinch(scale: scale, state: state)
                    }
                )
                .frame(width: proxy.size.width, height: proxy.size.height)

                if let image = model.referenceImage, model.isReferenceVisible {
                    ReferenceOverlayView(image: image, opacity: model.referenceOpacity)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }

                if settings.showsGrid {
                    GridView()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }

                if let focusPoint = model.focusIndicatorPoint {
                    FocusIndicatorView(point: focusPoint)
                }

                if model.authorization != .authorized {
                    permissionView
                } else if case let .unavailable(message) = model.sessionState {
                    unavailableView(message)
                } else {
                    cameraChrome
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .background(.black)
            .simultaneousGesture(overlayOpacityGesture)
        }
        .ignoresSafeArea()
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
        VStack(spacing: 12) {
            topControls

            if let countdown = model.timerCountdown {
                Text("\(countdown)")
                    .font(.system(size: 72, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.65), radius: 8)
                    .accessibilityLabel("Timer: \(countdown) seconds")
                    .onTapGesture { model.cancelTimer() }
            }

            if model.referenceImage != nil {
                referenceOpacityControl
            }

            Spacer()

            VStack(spacing: 12) {
                if let text = model.opacityHUDText {
                    OpacityHUD(text: text)
                }

                if model.focusIndicatorPoint != nil {
                    exposureControl
                }

                zoomControls
                shutterControls
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .safeAreaPadding(.top, 8)
        .safeAreaPadding(.bottom, 12)
    }

    private var topControls: some View {
        HStack(spacing: 14) {
            Menu {
                ForEach(CameraFlashMode.allCases) { flash in
                    Button {
                        model.flashMode = flash
                    } label: {
                        Label(flash.label, systemImage: model.flashMode == flash ? "checkmark" : "")
                    }
                }
            } label: {
                cameraIcon(model.flashMode == .off ? "bolt.slash.fill" : "bolt.fill")
            }
            .disabled(!model.hasFlash)
            .opacity(model.hasFlash ? 1 : 0.45)
            .accessibilityLabel("Flash, \(model.flashMode.label)")

            Menu {
                ForEach(CameraTimer.allCases) { timer in
                    Button {
                        model.timer = timer
                    } label: {
                        Label(timer.label, systemImage: model.timer == timer ? "checkmark" : "")
                    }
                }
            } label: {
                cameraIcon("timer")
            }
            .accessibilityLabel("Timer, \(model.timer.label)")

            Button {
                settings.showsGrid.toggle()
            } label: {
                cameraIcon(settings.showsGrid ? "grid" : "grid")
                    .opacity(settings.showsGrid ? 1 : 0.65)
            }
            .accessibilityLabel(settings.showsGrid ? "Hide grid" : "Show grid")

            Menu {
                ForEach(CaptureAspectRatio.allCases) { aspect in
                    Button {
                        model.aspectRatio = aspect
                    } label: {
                        Label(aspect.label, systemImage: model.aspectRatio == aspect ? "checkmark" : "")
                    }
                }
            } label: {
                Text(model.aspectRatio.label)
                    .font(.caption.weight(.bold))
                    .frame(width: 40, height: 36)
                    .background(.black.opacity(0.42), in: Circle())
            }
            .accessibilityLabel("Aspect ratio, \(model.aspectRatio.label)")

            Spacer()

            if model.referenceImage != nil {
                Menu {
                    Button(model.isReferenceVisible ? "Hide Reference" : "Show Reference") {
                        model.isReferenceVisible.toggle()
                    }
                    Button("Clear Reference", role: .destructive) {
                        model.clearReference()
                        selectedReference = nil
                    }
                } label: {
                    cameraIcon("square.on.square")
                }
                .accessibilityLabel("Reference photo controls")
            }
        }
    }

    private var exposureControl: some View {
        HStack(spacing: 8) {
            Image(systemName: "sun.min.fill")
            Slider(
                value: Binding(
                    get: { Double(model.exposureBias) },
                    set: { model.setExposureBias(Float($0)) }
                ),
                in: Double(model.minimumExposureBias)...Double(model.maximumExposureBias)
            )
            .frame(maxWidth: 180)
            Image(systemName: "sun.max.fill")
        }
        .font(.caption)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.black.opacity(0.55), in: Capsule())
        .accessibilityLabel("Exposure compensation")
    }

    private var referenceOpacityControl: some View {
        Text("Reference \(Int((model.referenceOpacity * 100).rounded()))%")
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.black.opacity(0.55), in: Capsule())
            .accessibilityElement()
            .accessibilityLabel("Reference opacity")
            .accessibilityValue("\(Int((model.referenceOpacity * 100).rounded())) percent")
            .accessibilityHint("Swipe up or down to adjust in ten percent steps.")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    model.adjustReferenceOpacity(by: 0.1)
                case .decrement:
                    model.adjustReferenceOpacity(by: -0.1)
                @unknown default:
                    break
                }
            }
    }

    private var zoomControls: some View {
        HStack(spacing: 10) {
            ForEach(model.zoomPresets) { preset in
                Button(preset.label) {
                    model.selectZoomPreset(preset)
                }
                .font(.caption.weight(model.zoomFactor == preset.factor ? .bold : .regular))
                .foregroundStyle(model.zoomFactor == preset.factor ? .black : .white)
                .frame(minWidth: 38, minHeight: 30)
                .background(model.zoomFactor == preset.factor ? .white : .black.opacity(0.45), in: Capsule())
                .accessibilityLabel("Zoom \(preset.label)")
            }
        }
    }

    private var shutterControls: some View {
        HStack(spacing: 22) {
            referencePicker

            Button { model.triggerShutter() } label: {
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
            .disabled(model.isCapturing || model.timerCountdown != nil)
            .accessibilityLabel(model.isCapturing ? "Capturing photo" : "Shutter")

            Button { model.switchCamera() } label: {
                Image(systemName: "camera.rotate")
                    .font(.title2)
                    .frame(width: 54, height: 54)
                    .background(.black.opacity(0.45), in: Circle())
            }
            .accessibilityLabel(model.cameraPosition == .back ? "Switch to front camera" : "Switch to rear camera")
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

    private func cameraIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.body.weight(.semibold))
            .frame(width: 36, height: 36)
            .background(.black.opacity(0.42), in: Circle())
    }

    private var overlayOpacityGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard model.referenceImage != nil,
                      abs(value.translation.height) > abs(value.translation.width) else { return }
                if overlayGestureStartOpacity == nil {
                    overlayGestureStartOpacity = model.referenceOpacity
                }
                guard let overlayGestureStartOpacity else { return }
                model.setReferenceOpacity(overlayGestureStartOpacity - value.translation.height / 300)
            }
            .onEnded { _ in
                if overlayGestureStartOpacity != nil {
                    model.finishOpacityAdjustment()
                }
                overlayGestureStartOpacity = nil
            }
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
