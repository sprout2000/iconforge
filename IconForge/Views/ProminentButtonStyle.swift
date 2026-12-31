import SwiftUI

/// A filled capsule for the main actions.
struct ProminentButtonStyle: ButtonStyle {
    var color = Theme.blue.fill
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 15)
            .frame(height: 28)
            .background(color, in: .capsule)
            .brightness(configuration.isPressed ? -0.08 : 0)
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(.capsule)
    }
}
