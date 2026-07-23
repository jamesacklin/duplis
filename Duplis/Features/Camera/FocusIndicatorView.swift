import SwiftUI

struct FocusIndicatorView: View {
    let point: CGPoint

    var body: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .stroke(.yellow, lineWidth: 2)
            .frame(width: 72, height: 72)
            .position(point)
            .shadow(color: .black.opacity(0.5), radius: 2)
            .accessibilityHidden(true)
    }
}
