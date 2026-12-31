import SwiftUI

@main
struct CosmoGulpApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
    }
}

struct ContentView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ZStack {
            switch model.screen {
            case .title:
                TitleView(model: model)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            case .map:
                LevelMapView(model: model)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .play(let id):
                GamePlayView(model: model, levelId: id)
                    .id(id)
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: model.screen)
        .onAppear {
            SoundPlayer.shared.startIfNeeded()
        }
    }
}
