import SwiftUI

struct ContentView: View {
    let model: ForgeModel
    @State private var isDropTargeted = false
    @State private var isAlertClosing = false

    static let size = CGSize(width: 820, height: 585)

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(spacing: 12) {
                DropZoneView(image: model.image, isTargeted: isDropTargeted, isOpening: model.isOpening)
                Button {
                    model.chooseImage()
                } label: {
                    Label("Choose File…", systemImage: "folder")
                }
                .buttonStyle(ProminentButtonStyle())
                .disabled(!model.canOpen)
            }
            .frame(width: 300)

            if let image = model.image {
                ImagePanel(model: model, image: image)
            } else {
                introduction
            }
        }
        .padding(20)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
        .background(Theme.background, ignoresSafeAreaEdges: [])
        .overlay(alignment: .top) { Divider() }
        // The whole window takes files, not only the drop zone.
        .onDrop(of: [.fileURL], delegate: FileDrop(model: model, isTargeted: $isDropTargeted))
        .alert("Something went wrong",
               isPresented: Binding(get: { model.errorMessage != nil && !isAlertClosing },
                                    set: { if !$0 { closeAlert() } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
    }

    /// Leaves a moment without a message, so that SwiftUI surely shows the next one. Otherwise, the commands stay off.
    private func closeAlert() {
        model.dismissError()
        isAlertClosing = true
        Task { isAlertClosing = false }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Create ICO and ICNS from PNG / SVG")
                .font(.system(size: 22, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(height: 26)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                ForEach(IconFormat.allCases) { FormatBadge(format: $0) }
            }
            .padding(.top, 10)
            RequirementsCard()
                .padding(.top, 18)
        }
    }
}

/// Takes a file only while the model can open it. Otherwise, nothing is highlighted.
private struct FileDrop: DropDelegate {
    let model: ForgeModel
    @Binding var isTargeted: Bool

    func validateDrop(info: DropInfo) -> Bool { model.canOpen && info.hasItemsConforming(to: [.fileURL]) }

    func dropEntered(info: DropInfo) { isTargeted = true }

    func dropExited(info: DropInfo) { isTargeted = false }

    func performDrop(info: DropInfo) -> Bool {
        isTargeted = false
        guard model.canOpen, let file = info.itemProviders(for: [.fileURL]).first else { return false }
        let (urls, continuation) = AsyncThrowingStream<URL, any Error>.makeStream()
        _ = file.loadObject(ofClass: URL.self) { url, error in
            if let url { continuation.yield(url) }
            continuation.finish(throwing: url == nil ? error : nil)
        }
        // Right away, so that nothing else starts before the file arrives.
        return model.open {
            for try await url in urls { return url }
            throw CocoaError(.fileReadUnknown)
        } != nil
    }
}

#Preview {
    ContentView(model: ForgeModel())
}
