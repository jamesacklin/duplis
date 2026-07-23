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

enum CameraChromeLayout {
    static func portraitTopY(containerHeight: CGFloat, safeAreaTop: CGFloat) -> CGFloat {
        max(safeAreaTop + 28, min(containerHeight * 0.075, 72))
    }

    static func portraitShutterY(containerHeight: CGFloat, safeAreaBottom: CGFloat) -> CGFloat {
        containerHeight - max(safeAreaBottom + 44, 64)
    }

    static func landscapeControlX(
        containerWidth: CGFloat,
        safeAreaLeading: CGFloat,
        safeAreaTrailing: CGFloat
    ) -> (leading: CGFloat, trailing: CGFloat) {
        let railHalfWidth: CGFloat = 38
        let controlEdgeInset = min(max(containerWidth * 0.13, 96), 132)
        return (
            max(safeAreaLeading + railHalfWidth, controlEdgeInset),
            min(containerWidth - safeAreaTrailing - railHalfWidth, containerWidth - controlEdgeInset)
        )
    }
}

private enum FirstRunTutorialStep: Int, CaseIterable {
    case reference
    case opacity
    case controls

    var next: FirstRunTutorialStep? {
        FirstRunTutorialStep(rawValue: rawValue + 1)
    }
}

struct CameraScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = CameraModel()
    @StateObject private var settings = AppSettings()
    @State private var selectedReference: PhotosPickerItem?
    @State private var overlayGestureStartOpacity: CGFloat?
    @State private var tutorialStep: FirstRunTutorialStep = .reference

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

                if shouldShowFirstRunTutorial {
                    FirstRunTutorialOverlay(
                        step: tutorialStep,
                        viewfinderFrame: viewfinderFrame,
                        containerSize: proxy.size,
                        safeAreaInsets: proxy.safeAreaInsets,
                        onNext: advanceTutorial,
                        onSkip: completeTutorial
                    )
                    .transition(.opacity)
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
            Task {
                await model.loadReference(from: newValue)
                if model.referenceImage != nil, tutorialStep == .reference {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        tutorialStep = .opacity
                    }
                }
            }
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

            if model.isAlignmentModeEnabled {
                FrameAlignmentGuideOverlay(guidance: model.alignmentGuidance)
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
        let topY = CameraChromeLayout.portraitTopY(
            containerHeight: containerSize.height,
            safeAreaTop: safeAreaInsets.top
        )
        let shutterY = CameraChromeLayout.portraitShutterY(
            containerHeight: containerSize.height,
            safeAreaBottom: safeAreaInsets.bottom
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
        let controlX = CameraChromeLayout.landscapeControlX(
            containerWidth: containerSize.width,
            safeAreaLeading: safeAreaInsets.leading,
            safeAreaTrailing: safeAreaInsets.trailing
        )

        return ZStack {
            landscapeUtilityControls
                .padding(.horizontal, 8)
                .padding(.vertical, 10)
                .background(.black.opacity(0.34), in: Capsule())
                .position(x: controlX.leading, y: containerSize.height / 2)

            VStack(spacing: 26) {
                referencePicker
                shutterButton
                switchCameraButton
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 12)
            .background(.black.opacity(0.34), in: Capsule())
            .position(x: controlX.trailing, y: containerSize.height / 2)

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
            alignmentControl
            referenceControl
        }
    }

    private var landscapeUtilityControls: some View {
        VStack(spacing: 4) {
            flashControl
            timerControl
            gridControl
            aspectControl
            alignmentControl
            referenceControl
        }
    }

    private var alignmentControl: some View {
        Button {
            model.toggleAlignmentMode()
        } label: {
            cameraIcon("viewfinder")
                .foregroundStyle(model.isAlignmentModeEnabled ? Color.blue : Color.white)
                .overlay(alignment: .topTrailing) {
                    Text("AI")
                        .font(.system(size: 7, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 2)
                        .background(.blue, in: Capsule())
                        .offset(x: 2, y: -2)
                }
        }
        .accessibilityLabel(model.isAlignmentModeEnabled ? "Turn off AI alignment" : "Turn on AI alignment")
        .accessibilityHint(
            model.referenceImage == nil
                ? "Choose a reference photo to receive frame guidance."
                : "Compares the live camera with your reference photo."
        )
    }

    private var flashControl: some View {
        Menu {
            ForEach(CameraFlashMode.allCases) { flash in
                Button {
                    model.flashMode = flash
                } label: {
                    if model.flashMode == flash {
                        Label(flash.label, systemImage: "checkmark")
                    } else {
                        Text(flash.label)
                    }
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
                    if model.timer == timer {
                        Label(timer.label, systemImage: "checkmark")
                    } else {
                        Text(timer.label)
                    }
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
                    if model.aspectRatio == aspect {
                        Label(aspect.label, systemImage: "checkmark")
                    } else {
                        Text(aspect.label)
                    }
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
                    if tutorialStep == .opacity {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            tutorialStep = .controls
                        }
                    }
                }
                overlayGestureStartOpacity = nil
            }
    }

    private var shouldShowFirstRunTutorial: Bool {
        !settings.hasCompletedFirstRunTutorial
            && model.authorization == .authorized
            && model.sessionState == .running
    }

    private func advanceTutorial() {
        guard let next = tutorialStep.next else {
            completeTutorial()
            return
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            tutorialStep = next
        }
    }

    private func completeTutorial() {
        withAnimation(.easeOut(duration: 0.2)) {
            settings.completeFirstRunTutorial()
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

private struct FirstRunTutorialOverlay: View {
    let step: FirstRunTutorialStep
    let viewfinderFrame: CGRect
    let containerSize: CGSize
    let safeAreaInsets: EdgeInsets
    let onNext: () -> Void
    let onSkip: () -> Void

    var body: some View {
        ZStack {
            spotlightScrim
                .allowsHitTesting(false)

            spotlightOutlines
                .allowsHitTesting(false)

            tutorialCard
                .frame(maxWidth: 340)
                .position(x: containerSize.width / 2, y: containerSize.height / 2)
        }
        .frame(width: containerSize.width, height: containerSize.height)
        .foregroundStyle(.white)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Camera tutorial")
    }

    private var spotlightScrim: some View {
        Color.black.opacity(0.48)
            .mask {
                Rectangle()
                    .overlay {
                        ForEach(Array(spotlightFrames.enumerated()), id: \.offset) { _, frame in
                            RoundedRectangle(cornerRadius: spotlightCornerRadius, style: .continuous)
                                .frame(width: frame.width, height: frame.height)
                                .position(x: frame.midX, y: frame.midY)
                                .blendMode(.destinationOut)
                        }
                    }
                    .compositingGroup()
            }
    }

    private var spotlightOutlines: some View {
        ZStack {
            ForEach(Array(spotlightFrames.enumerated()), id: \.offset) { _, frame in
                RoundedRectangle(cornerRadius: spotlightCornerRadius, style: .continuous)
                    .stroke(.blue, lineWidth: 2)
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
                    .shadow(color: .blue.opacity(0.55), radius: 8)
            }
        }
    }

    private var tutorialCard: some View {
        VStack(spacing: 14) {
            Image(systemName: stepIcon)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.blue)
                .frame(height: 34)

            Text(stepTitle)
                .font(.title3.weight(.bold))

            Text(stepMessage)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.82))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if step == .opacity {
                swipeIndicator
            }

            HStack(spacing: 14) {
                Button("Skip", action: onSkip)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.72))
                    .accessibilityIdentifier("tutorialSkip")

                Spacer()

                HStack(spacing: 5) {
                    ForEach(FirstRunTutorialStep.allCases, id: \.rawValue) { item in
                        Capsule()
                            .fill(item == step ? Color.blue : Color.white.opacity(0.28))
                            .frame(width: item == step ? 16 : 6, height: 6)
                    }
                }
                .accessibilityHidden(true)

                Spacer()

                Button(step.next == nil ? "Done" : "Next", action: onNext)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.blue, in: Capsule())
                    .accessibilityIdentifier(step.next == nil ? "tutorialDone" : "tutorialNext")
            }
        }
        .padding(20)
        .background(.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.14), lineWidth: 1)
        }
        .padding(.horizontal, 20)
    }

    private var swipeIndicator: some View {
        PhaseAnimator([false, true]) { phase in
            HStack(spacing: 8) {
                Image(systemName: "chevron.up")
                Text("Swipe vertically")
                    .font(.caption.weight(.semibold))
                Image(systemName: "chevron.down")
            }
            .foregroundStyle(.blue)
            .offset(y: phase ? 3 : -3)
        } animation: { _ in
            .easeInOut(duration: 0.7)
        }
        .accessibilityHidden(true)
    }

    private var spotlightFrames: [CGRect] {
        let isLandscape = containerSize.width > containerSize.height
        switch step {
        case .reference:
            let anchor: CGPoint
            if isLandscape {
                let controlX = CameraChromeLayout.landscapeControlX(
                    containerWidth: containerSize.width,
                    safeAreaLeading: safeAreaInsets.leading,
                    safeAreaTrailing: safeAreaInsets.trailing
                )
                anchor = CGPoint(x: controlX.trailing, y: containerSize.height / 2 - 80)
            } else {
                let shutterY = CameraChromeLayout.portraitShutterY(
                    containerHeight: containerSize.height,
                    safeAreaBottom: safeAreaInsets.bottom
                )
                anchor = CGPoint(x: containerSize.width / 2 - 78, y: shutterY)
            }
            return [CGRect(x: anchor.x - 32, y: anchor.y - 32, width: 64, height: 64)]

        case .opacity:
            return [viewfinderFrame.insetBy(dx: 8, dy: 8)]

        case .controls:
            if isLandscape {
                let controlX = CameraChromeLayout.landscapeControlX(
                    containerWidth: containerSize.width,
                    safeAreaLeading: safeAreaInsets.leading,
                    safeAreaTrailing: safeAreaInsets.trailing
                )
                return [
                    CGRect(x: controlX.leading - 42, y: containerSize.height / 2 - 124, width: 84, height: 248),
                    CGRect(x: controlX.trailing - 42, y: containerSize.height / 2 - 116, width: 84, height: 232)
                ]
            }

            let topY = CameraChromeLayout.portraitTopY(
                containerHeight: containerSize.height,
                safeAreaTop: safeAreaInsets.top
            )
            let shutterY = CameraChromeLayout.portraitShutterY(
                containerHeight: containerSize.height,
                safeAreaBottom: safeAreaInsets.bottom
            )
            return [
                CGRect(x: containerSize.width / 2 - 126, y: topY - 30, width: 252, height: 60),
                CGRect(x: containerSize.width / 2 - 112, y: shutterY - 46, width: 224, height: 92)
            ]
        }
    }

    private var spotlightCornerRadius: CGFloat {
        step == .opacity ? 28 : 32
    }

    private var stepIcon: String {
        switch step {
        case .reference: "photo.on.rectangle.angled"
        case .opacity: "circle.lefthalf.filled"
        case .controls: "camera.aperture"
        }
    }

    private var stepTitle: String {
        switch step {
        case .reference: "Choose a reference"
        case .opacity: "Dial in the match"
        case .controls: "Frame, focus, shoot"
        }
    }

    private var stepMessage: String {
        switch step {
        case .reference:
            "Tap the highlighted photo button to choose a shot you want to match. The camera remains live behind it."
        case .opacity:
            "Swipe up or down anywhere on the viewfinder. Reference opacity adjusts continuously from 10% to 90%."
        case .controls:
            "Tap to focus, pinch to zoom, or use flash, timer, grid, aspect ratio, and camera switching. The reference is never saved into your photo."
        }
    }
}

private struct FrameAlignmentGuideOverlay: View {
    let guidance: FrameAlignmentGuidance

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                switch guidance.phase {
                case .guiding, .aligned:
                    alignmentReticle(in: proxy.size)
                    guidanceBadge
                        .position(x: proxy.size.width / 2, y: proxy.size.height - 34)

                case .needsReference, .analyzing, .searching, .unavailable:
                    stateBadge
                        .position(x: proxy.size.width / 2, y: proxy.size.height / 2)

                case .inactive:
                    EmptyView()
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(guidance.instruction)
    }

    private func alignmentReticle(in size: CGSize) -> some View {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let travel = min(size.width, size.height) * 0.22
        let targetOffset = CGPoint(
            x: clamped(guidance.visualOffset.x / 0.25) * travel,
            y: clamped(guidance.visualOffset.y / 0.25) * travel
        )
        let targetCenter = CGPoint(
            x: center.x + targetOffset.x,
            y: center.y + targetOffset.y
        )
        let targetScale = min(max(guidance.scale, 0.78), 1.24)
        let color: Color = guidance.phase == .aligned ? .green : .blue

        return ZStack {
            Path { path in
                path.move(to: center)
                path.addLine(to: targetCenter)
            }
            .stroke(color.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))

            Circle()
                .stroke(.white.opacity(0.9), lineWidth: 2)
                .frame(width: 72, height: 72)
                .position(center)

            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(color, style: StrokeStyle(lineWidth: 3, dash: [8, 5]))
                .frame(width: 88 * targetScale, height: 68 * targetScale)
                .rotationEffect(.degrees(guidance.rotationDegrees))
                .position(targetCenter)
                .shadow(color: color.opacity(0.55), radius: 7)

            if guidance.phase == .aligned {
                Image(systemName: "checkmark")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.green)
                    .position(center)
            } else if hypot(targetOffset.x, targetOffset.y) > 8 {
                Image(systemName: "arrow.up")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(color)
                    .rotationEffect(.radians(atan2(targetOffset.y, targetOffset.x) + .pi / 2))
                    .position(
                        x: center.x + targetOffset.x * 0.52,
                        y: center.y + targetOffset.y * 0.52
                    )
            }
        }
    }

    private var guidanceBadge: some View {
        Label(
            guidance.instruction,
            systemImage: guidance.phase == .aligned ? "checkmark.circle.fill" : "viewfinder"
        )
        .font(.caption.weight(.semibold))
        .foregroundStyle(guidance.phase == .aligned ? Color.green : Color.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.black.opacity(0.7), in: Capsule())
    }

    private var stateBadge: some View {
        VStack(spacing: 9) {
            if guidance.phase == .analyzing {
                ProgressView()
                    .tint(.white)
            } else {
                Image(systemName: stateIcon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(guidance.phase == .unavailable ? Color.orange : Color.blue)
            }

            Text(guidance.instruction)
                .font(.caption.weight(.semibold))
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var stateIcon: String {
        switch guidance.phase {
        case .needsReference: "photo.badge.plus"
        case .searching: "viewfinder"
        case .unavailable: "exclamationmark.triangle.fill"
        default: "viewfinder"
        }
    }

    private func clamped(_ value: CGFloat) -> CGFloat {
        min(max(value, -1), 1)
    }
}
