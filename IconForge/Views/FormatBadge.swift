import SwiftUI

/// Names a format and the system that uses it.
struct FormatBadge: View {
    let format: IconFormat

    var body: some View {
        HStack(spacing: 6) {
            Text(verbatim: format.name)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .frame(height: 17)
                .background(format.tint.fill, in: .capsule)
            Text(verbatim: format.platform)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(format.tint.text)
        }
        .padding(.leading, 3)
        .padding(.trailing, 10)
        .frame(height: 23)
        .background(format.tint.fill.opacity(0.18), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}
