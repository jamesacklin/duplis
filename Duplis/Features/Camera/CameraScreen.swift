import SwiftUI

struct CameraScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = CameraModel()

    var body: some View {
        ZStack {
            CameraPreview(session: model.service.session)
                .ignoresSafeArea()

            if model.authorization != .authorized {
                permissionView
            } else if case let .unavailable(message) = model.sessionState {
                unavailableView(message)
            } else {
                VStack {
                    Spacer()
                    Text("Preparing camera…")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .opacity(model.sessionState == .running ? 0 : 1)
                        .padding(.bottom, 44)
                }
            }
        }
        .background(.black)
        .task { model.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.start()
            } else {
                model.stop()
            }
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

