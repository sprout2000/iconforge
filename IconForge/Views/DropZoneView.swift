import SwiftUI

/// Invites to drop a file, and shows the image once there is one.
struct DropZoneView: View {
    let image: ForgeModel.OpenedImage?
    let isTargeted: Bool
    let isOpening: Bool

    private let shape = RoundedRectangle(cornerRadius: 16)

    var body: some View {
        Group {
            if let image {
                IconImage(icon: image.preview, side: 260)
                    .clipShape(.rect(cornerRadius: 8))
            } else {
                invitation
            }
        }
        .frame(width: 300, height: 300)
        .background {
            shape.fill(LinearGradient(colors: [Theme.purple.fill.color, Theme.blue.fill.color, Theme.teal.color],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                .opacity(isTargeted ? 0.22 : 0.1)
        }
        .overlay {
            shape.strokeBorder(Theme.accent.opacity(isTargeted ? 1 : 0.7),
                               style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
        }
        .animation(.easeOut(duration: 0.15), value: isTargeted)
        .overlay {
            if isOpening {
                ProgressView()
                    .padding(12)
                    .background(.regularMaterial, in: .rect(cornerRadius: 10))
                    // Most images open before it would appear.
                    .transition(.asymmetric(insertion: .opacity.animation(.default.delay(0.4)), removal: .identity))
            }
        }
        .animation(.default, value: isOpening)
    }

    private var invitation: some View {
        VStack(spacing: 14) {
            Image(systemName: "square.and.arrow.down")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 88, height: 88)
                .background(Theme.accent, in: .circle)
                .shadow(color: Theme.blue.fill.color.opacity(0.25), radius: 6, y: 3)
                .accessibilityHidden(true)
            Text("Drop a PNG or SVG\nhere")
                .font(.system(size: 13, weight: .semibold))
                .multilineTextAlignment(.center)
        }
    }
}

/// An icon on a checkerboard, which shows through where the icon is transparent.
struct IconImage: View {
    let icon: RenderedIcon
    /// In points.
    let side: CGFloat
    var interpolation = Image.Interpolation.high

    var body: some View {
        if let image = NSImage(data: icon.png) {
            Image(nsImage: image)
                .resizable()
                .interpolation(interpolation)
                .frame(width: side, height: side)
                .background { Checkerboard() }
                .accessibilityHidden(true)
        }
    }
}

private struct Checkerboard: View {
    private static let square: CGFloat = 8

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.checkerLight.color))
            var dark = Path()
            for row in 0..<Int((size.height / Self.square).rounded(.up)) {
                for column in 0..<Int((size.width / Self.square).rounded(.up)) where (row + column) % 2 == 1 {
                    dark.addRect(CGRect(x: CGFloat(column) * Self.square, y: CGFloat(row) * Self.square,
                                        width: Self.square, height: Self.square))
                }
            }
            context.fill(dark, with: .color(Theme.checkerDark.color))
        }
    }
}
