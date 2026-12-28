import SwiftUI

@main
struct VictorSierraApp: App {
    @State private var model = GameModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            TableView()
                .environment(model)
                .persistentSystemOverlays(.hidden)
                .statusBarHidden()
                .preferredColorScheme(.dark)
                .onChange(of: phase) { _, now in if now != .active { model.leave() } else { model.resume() } }
        }
    }
}

/// The whole game: the chart table on the left, the marine radio on the right.
struct TableView: View {
    @Environment(GameModel.self) private var model

    var body: some View {
        GeometryReader { g in
            let scale = g.size.height / Panel.size.height, panel = Panel.size.width * scale
            HStack(spacing: 0) {
                ChartView(size: CGSize(width: max(g.size.width - panel, 100), height: g.size.height))
                    .frame(width: max(g.size.width - panel, 100), height: g.size.height)
                    .clipped()
                RadioPanel()
                    .frame(width: Panel.size.width, height: Panel.size.height)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: panel, height: g.size.height, alignment: .topLeading)
            }
        }
        .background(Color.black)
        .ignoresSafeArea()
    }
}
