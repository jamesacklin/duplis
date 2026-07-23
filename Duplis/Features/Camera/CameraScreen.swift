import PhotosUI
import SwiftUI
import UIKit

enum ViewfinderLayout {
    static func frame(in container: CGSize, aspectRatio: CaptureAspectRatio) -> CGRect {
        guard container.width > 0, container.height > 0 else { return .zero }

        let size: CGSize
        if container.width > container.height {
            size = CGSize(
                width: min(container.width, container.height * aspectRatio.ratio),
                height: container.height
            )
        } else {
            size = CGSize(
                width: container.width,
                height: min(container.height, container.width * aspectRatio.ratio)
            )
        }

        return CGRect(
            x: (container.width - size.width) / 2,
            y: (container.height - size.height) / 2,
            width: size.width,
            height: size.height
        )
    }
}

struct CameraScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = CameraModel()
    @StateObject private var settings = AppSettings()
    @State private var selectedReference: PhotosPickerItem?
    @State private var overlayGestureStartOpacity: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            let viewfinderFrame = ViewfinderLayout.frame(in: proxy.size, aspectRatio: model.aspectRatio)
            ZStack {
                Color.black

                viewfinder
                    .frame(width: viewfinderFrame.width, height: viewfinderFrame.height)
                    .position(x: viewfinderFrame.midX, y: viewfinderFrame.midY)

                if model.authorization != .authorized {
                    permissionView
                } else if case let .unavailable(message) = model.sessionState {
                    unavailableView(message)
                } else {
                    cameraChrome(
                        viewfinderFrame: viewfinderFrame,
                        containerSize: proxy.size,
                        safeAreaInsets: proxy.safeAreaInsets
                    )
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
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

    private var viewfinder: some View {
        ZStack {
            CameraPreview(
                session: model.service.session,
                onFocusRequested: { devicePoint, displayPoint in
                    model.focus(at: devicePoint, displayPoint: displayPoint)
                },
                onPinch: { scale, state in
                    model.handlePinch(scale: scale, state: state)
                },
                onRotationAngleChanged: { angle in
                    model.setVideoRotationAngle(angle)
                }
            )

            if let image = model.referenceImage, model.isReferenceVisible {
                ReferenceOverlayView(image: image, opacity: model.referenceOpacity)
            }

            if settings.showsGrid {
                GridView()
            }

            if let focusPoint = model.focusIndicatorPoint {
                FocusIndicatorView(point: focusPoint)
            }
        }
        .clipped()
        .contentShape(Rectangle())
        .simultaneousGesture(overlayOpacityGesture)
    }

    @ViewBuilder
    private func cameraChrome(
        viewfinderFrame: CGRect,
        containerSize: CGSize,
        safeAreaInsets: EdgeInsets
    ) -> some View {
        if containerSize.width > containerSize.height {
            landscapeChrome(
                viewfinderFrame: viewfinderFrame,
                containerSize: containerSize,
                safeAreaInsets: safeAreaInsets
            )
        } else {
            portraitChrome(
                viewfinderFrame: viewfinderFrame,
                containerSize: containerSize,
                safeAreaInsets: safeAreaInsets
            )
        }
    }

    private func portraitChrome(
        viewfinderFrame: CGRect,
        containerSize: CGSize,
        safeAreaInsets: EdgeInsets
    ) -> some View {
        let topY = max(safeAreaInsets.top + 28, viewfinderFrame.minY / 2)
        let shutterY = min(
            containerSize.height - safeAreaInsets.bottom - 44,
            viewfinderFrame.maxY + (containerSize.height - viewfinderFrame.maxY) / 2
        )

        return ZStack {
            topControls
                .position(x: containerSize.width / 2, y: topY)

            if let countdown = model.timerCountdown {
                timerCountdown(countdown)
                    .position(x: viewfinderFrame.midX, y: viewfinderFrame.midY)
            }

            if let text = model.opacityHUDText {
                OpacityHUD(text: text)
                    .position(x: viewfinderFrame.midX, y: viewfinderFrame.minY + 42)
            }

            if let text = model.zoomHUDText {
                OpacityHUD(text: text)
                    .position(x: viewfinderFrame.midX, y: viewfinderFrame.maxY - 32)
            }

            shutterControls
                .position(x: containerSize.width / 2, y: shutterY)
        }
        .frame(width: containerSize.width, height: containerSize.height)
        .foregroundStyle(.white)
    }

    private func landscapeChrome(
        viewfinderFrame: CGRect,
        containerSize: CGSize,
        safeAreaInsets: EdgeInsets
    ) -> some View {
        let railHalfWidth: CGFloat = 38
        let minimumDeviceEdgeInset: CGFloat = 78
        let leadingX = max(
            viewfinderFrame.minX + railHalfWidth,
            safeAreaInsets.leading + railHalfWidth,
            minimumDeviceEdgeInset
        )
        let trailingX = min(
            viewfinderFrame.maxX - railHalfWidth,
            containerSize.width - safeAreaInsets.trailing - railHalfWidth,
            containerSize.width - minimumDeviceEdgeInset
        )

        return ZStack {
            landscapeUtilityControls
                .padding(.horizontal, 8)
                .padding(.vertical, 10)
                .background(.black.opacity(0.34), in: Capsule())
                .position(x: leadingX, y: viewfinderFrame.midY)

            VStack(spacing: 26) {
                referencePicker
                shutterButton
                switchCameraButton
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 12)
            .background(.black.opacity(0.34), in: Capsule())
            .position(x: trailingX, y: viewfinderFrame.midY)

            if let countdown = model.timerCountdown {
                timerCountdown(countdown)
                    .position(x: viewfinderFrame.midX, y: viewfinderFrame.midY)
            }

            if let text = model.opacityHUDText {
                OpacityHUD(text: text)
                    .position(x: viewfinderFrame.midX, y: viewfinderFrame.minY + 36)
            }

            if let text = model.zoomHUDText {
                OpacityHUD(text: text)
                    .position(x: viewfinderFrame.midX, y: viewfinderFrame.maxY - 32)
            }
        }
        .frame(width: containerSize.width, height: containerSize.height)
        .foregroundStyle(.white)
    }

    private var topControls: some View {
        HStack(spacing: 6) {
            flashControl
            timerControl
            gridControl
            aspectControl
            referenceControl
        }
    }

    private var landscapeUtilityControls: some View {
        VStack(spacing: 4) {
            flashControl
            timerControl
            gridControl
            aspectControl
            referenceControl
        }
    }

    private var flashControl: some View {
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
        .opacity(model.hasFlash ? 1 : 0.42)
        .accessibilityLabel("Flash, \(model.flashMode.label)")
    }

    private var timerControl: some View {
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
    }

    private var gridControl: some View {
        Button {
            settings.showsGrid.toggle()
        } label: {
            cameraIcon("grid")
                .opacity(settings.showsGrid ? 1 : 0.62)
        }
        .accessibilityLabel(settings.showsGrid ? "Hide grid" : "Show grid")
    }

    private var aspectControl: some View {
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
                .font(.caption2.weight(.bold))
                .frame(width: 32, height: 32)
                .background(.black.opacity(0.48), in: Circle())
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Aspect ratio, \(model.aspectRatio.label)")
    }

    @ViewBuilder
    private var referenceControl: some View {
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

    private var shutterControls: some View {
        HStack(spacing: 24) {
            referencePicker
            shutterButton
            switchCameraButton
        }
    }

    private var shutterButton: some View {
        Button { model.triggerShutter() } label: {
            Circle()
                .stroke(.white, lineWidth: 3)
                .frame(width: 64, height: 64)
                .overlay {
                    Circle()
                        .fill(.white)
                        .padding(5)
                        .scaleEffect(model.isCapturing ? 0.76 : 1)
                }
        }
        .disabled(model.isCapturing || model.timerCountdown != nil)
        .accessibilityLabel(model.isCapturing ? "Capturing photo" : "Shutter")
    }

    private var switchCameraButton: some View {
        Button { model.switchCamera() } label: {
            Image(systemName: "camera.rotate")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(.black.opacity(0.48), in: Circle())
        }
        .accessibilityLabel(model.cameraPosition == .back ? "Switch to front camera" : "Switch to rear camera")
    }

    private func timerCountdown(_ countdown: Int) -> some View {
        Text("\(countdown)")
            .font(.system(size: 60, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.65), radius: 8)
            .accessibilityLabel("Timer: \(countdown) seconds")
            .onTapGesture { model.cancelTimer() }
    }

    private var referencePicker: some View {
        let thumbnail = model.recentCapture
        return PhotosPicker(selection: $selectedReference, matching: .images) {
            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.8), lineWidth: 1))
            } else {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.48), in: Circle())
            }
        }
        .accessibilityLabel("Choose reference photo")
    }

    private func cameraIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.callout.weight(.semibold))
            .frame(width: 32, height: 32)
            .background(.black.opacity(0.48), in: Circle())
            .frame(width: 44, height: 44)
            .contentShape(Circle())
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
