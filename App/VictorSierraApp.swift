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
                .alert("Game Center is off", isPresented: $model.needsGameCenter) { Button("OK") {} } message: { Text("Turn it on in the Settings app, under Game Center, to compare scores. Your own scores are kept here either way.") }
                .onAppear { CloseShapes.warm() }
                .onChange(of: phase) { _, now in model.follow(now) }
        }
    }
}

/// The whole game. In a case: the chart table, and the marine radio on the right, which slides away to show more chart. Outside one: the menu, with no radio.
struct TableView: View {
    @Environment(GameModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var lessMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { g in
            let scale = g.size.height / Panel.size.height, panel = Panel.size.width * scale, away = model.radioIsAway
            let open = max(g.size.width - panel, 100), slide: Animation? = lessMotion ? nil : .easeInOut(duration: 0.35)
            if let storm = model.storm { StormStage(desk: storm, size: g.size) } else if model.isAtMenu { MenuStage(size: g.size) } else { ZStack(alignment: .topLeading) {
                ChartView(size: CGSize(width: away ? g.size.width : open, height: g.size.height), full: g.size)
                    .frame(width: g.size.width, height: g.size.height)
                    .clipped()
                if away, model.screen == .plan {
                    Planner(tone: Tone(night: model.isNight(system: scheme == .dark)), isBar: true)
                        .frame(width: g.size.width, height: g.size.height).transition(.opacity)
                }
                if !(away && model.isPlanning) {
                    let h = WeatherLegend.height(radar: model.showsRadar, clouds: model.showsClouds), spot = CGRect(x: WeatherLegend.left(away ? g.size.width : open, keys: model.weatherKeysOpen), y: 14, width: WeatherLegend.width, height: h)
                    WeatherLegend(tone: Tone(night: model.isNight(system: scheme == .dark))).offset(x: spot.minX, y: model.countdownsMoved >= 0 && model.countdownSpots.contains { $0.box.intersects(spot) } ? g.size.height - h - 8 - WeatherTime.height - WeatherTime.foot : spot.minY)
                    WeatherTime(tone: Tone(night: model.isNight(system: scheme == .dark))).frame(width: min((away ? g.size.width : open) - 80, 460)).offset(x: 64, y: g.size.height - WeatherTime.height - WeatherTime.foot)
                }
                ChartKeys()
                    .frame(width: 220, height: g.size.height, alignment: .topTrailing)
                    .offset(x: (away ? g.size.width - 6 : open) - 220)
                    .animation(slide, value: away)
                RadioPanel()
                    .frame(width: Panel.size.width, height: Panel.size.height)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: panel, height: g.size.height, alignment: .topLeading)
                    .offset(x: away ? g.size.width + 12 : open)
                    .animation(slide, value: away)
                    .accessibilityHidden(away)
            } }
        }
        .background(Color.black)
        .ignoresSafeArea()
    }
}
