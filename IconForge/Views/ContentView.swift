import SwiftUI

struct ContentView: View {
    let model: ForgeModel
    @State private var isDropTargeted = false

    static let size = CGSize(width: 820, height: 585)

    var body: some View {
        VStack(spacing: 20) {
            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 12) {
                    DropZoneView(image: model.image, isTargeted: isDropTargeted)
                    Button {
                        Task { await model.chooseImage() }
                    } label: {
                        Label("Choose File…", systemImage: "folder")
                    }
                    .buttonStyle(ProminentButtonStyle())
                }
                .frame(width: 300)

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
                    RequirementsCard(source: model.image?.source)
                        .padding(.top, 18)
                }
            }
            if let image = model.image {
                OutputPanel(model: model, image: image)
            }
        }
        .padding(20)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
        .background(Theme.background, ignoresSafeAreaEdges: [])
        .overlay(alignment: .top) { Divider() }
        // The whole window takes files, not only the drop zone.
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first(where: \.isFileURL) else { return false }
            Task { await model.open(url) }
            return true
        } isTargeted: { isDropTargeted = $0 }
        .alert("Something went wrong",
               isPresented: Binding(get: { model.errorMessage != nil },
                                    set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
    }
}

#Preview {
    ContentView(model: ForgeModel())
}
