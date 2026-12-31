import SwiftUI

/// Invites to drop a file, and shows the image once there is one.
struct DropZoneView: View {
    let image: ForgeModel.OpenedImage?
    let isTargeted: Bool

    private let shape = RoundedRectangle(cornerRadius: 16)

    var body: some View {
        Group {
            if let image {
                OpenedImageView(image: image)
            } else {
                invitation
            }
        }
        .frame(width: 300, height: 300)
        .background {
            shape.fill(LinearGradient(colors: [Theme.purple, Theme.blue, Theme.teal],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                .opacity(isTargeted ? 0.22 : 0.1)
        }
        .overlay {
            shape.strokeBorder(Theme.accent.opacity(isTargeted ? 1 : 0.7),
                               style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
        }
        .animation(.easeOut(duration: 0.15), value: isTargeted)
    }

    private var invitation: some View {
        VStack(spacing: 14) {
            Image(systemName: "square.and.arrow.down")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 88, height: 88)
                .background(Theme.accent, in: .circle)
                .shadow(color: Theme.blue.opacity(0.25), radius: 6, y: 3)
                .accessibilityHidden(true)
            Text("Drop a PNG or SVG\nhere")
                .font(.system(size: 13, weight: .semibold))
                .multilineTextAlignment(.center)
        }
    }
}

private struct OpenedImageView: View {
    let image: ForgeModel.OpenedImage

    var body: some View {
        VStack(spacing: 12) {
            IconImage(icon: image.preview, side: 208)
            VStack(spacing: 2) {
                Text(verbatim: image.source.url.lastPathComponent)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(verbatim: details)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
    }

    private var details: String {
        let source = image.source
        let side = { (length: Double) in length.formatted(.number.grouping(.never).precision(.fractionLength(0...2))) }
        let size = "\(side(source.width)) × \(side(source.height))"
        return source.isVector ? "SVG · \(size)" : "PNG · \(size) px"
    }
}

struct IconImage: View {
    let icon: RenderedIcon
    /// In points.
    let side: CGFloat

    var body: some View {
        if let image = NSImage(data: icon.png) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .frame(width: side, height: side)
                .accessibilityHidden(true)
        }
    }
}
