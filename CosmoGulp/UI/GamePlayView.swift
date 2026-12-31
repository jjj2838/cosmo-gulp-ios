import SpriteKit
import SwiftUI

struct GamePlayView: View {
    @ObservedObject var model: AppModel
    let levelId: Int
    @StateObject private var bridge = GameBridge()
    @State private var scene: GameScene?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let scene {
                    SpriteView(scene: scene, preferredFramesPerSecond: 120, options: [.ignoresSiblingOrder])
                        .ignoresSafeArea()
                        .accessibilityIdentifier("gameCanvas")
                } else {
                    Color.black.ignoresSafeArea()
                }

                hud
                if bridge.showLesson, let title = bridge.lessonTitle {
                    lessonCard(title: title, body: bridge.lessonBody ?? "")
                }
                if bridge.paused && bridge.outcome == .playing {
                    pausePanel
                }
                if case .won(let stars, let coins) = bridge.outcome {
                    resultPanel(won: true, stars: stars, coins: coins)
                }
                if bridge.outcome == .lost {
                    resultPanel(won: false, stars: 0, coins: 0)
                }
            }
            .onAppear { start(size: geo.size) }
            .onChange(of: geo.size) { _, newSize in
                start(size: newSize)
            }
        }
        .ignoresSafeArea()
    }

    private var hud: some View {
        VStack(spacing: 6) {
            HStack(alignment: .top) {
                timerPill
                Spacer()
                VStack(spacing: 4) {
                    StarRow(filled: liveStars, size: 22)
                    progressBar
                }
                Spacer()
                coinPill
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)

            orderHeader
            Spacer()
            bottomBar
        }
    }

    private var timerPill: some View {
        ZStack(alignment: .leading) {
            ArtImage(name: "ui_timer_pill")
                .frame(width: 128, height: 48)
            Text(timeString(bridge.timeLeft))
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.leading, 52)
        }
        .accessibilityIdentifier("timerPill")
    }

    private var coinPill: some View {
        ZStack {
            ArtImage(name: "ui_coin_pill")
                .frame(width: 118, height: 42)
            Text("\(model.progress.coins)")
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .offset(x: 4)
        }
    }

    private var progressBar: some View {
        let total = max(1, bridge.order.reduce(0) { $0 + $1.total })
        let left = bridge.order.reduce(0) { $0 + $1.remaining }
        let filled = CGFloat(total - left) / CGFloat(total)
        return ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.35)).frame(width: 120, height: 12)
            Capsule().fill(Color(red: 1, green: 0.35, blue: 0.7)).frame(width: 120 * filled, height: 12)
        }
    }

    private var orderHeader: some View {
        HStack(alignment: .top, spacing: 6) {
            ArtImage(name: bridge.mood.imageName)
                .frame(width: 92, height: 128)
            ZStack {
                ArtImage(name: "order_card_blank")
                    .frame(width: 210, height: 132)
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(bridge.order) { item in
                        HStack(spacing: 6) {
                            ArtImage(name: item.kind.orderIconName)
                                .frame(width: 22, height: 22)
                            Text("\(item.kind.displayName)  \(item.total - item.remaining)/\(item.total)")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color(red: 0.35, green: 0.22, blue: 0.12))
                        }
                    }
                    HStack(spacing: 6) {
                        ArtImage(name: "icon_order_sock")
                            .frame(width: 20, height: 20)
                        Text("HATED!")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(.red)
                    }
                }
                .padding(.horizontal, 16)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .accessibilityIdentifier("orderCard")
    }

    private var bottomBar: some View {
        HStack(alignment: .bottom) {
            Button {
                SoundPlayer.shared.play(.tap)
                scene?.setPaused(true)
                bridge.paused = true
            } label: {
                ArtImage(name: "ui_button_pause")
                    .frame(width: 68, height: 68)
            }
            .accessibilityIdentifier("pauseButton")

            Spacer()

            Button {
                scene?.useOrderUp()
            } label: {
                ArtImage(name: "ui_button_order_up")
                    .frame(width: 168, height: 78)
                    .opacity(bridge.orderUpAvailable ? 1 : 0.45)
            }
            .disabled(!bridge.orderUpAvailable || bridge.outcome != .playing)
            .accessibilityIdentifier("orderUpButton")

            Spacer()

            Button {
                scene?.useMagnet()
            } label: {
                ZStack(alignment: .bottom) {
                    ArtImage(name: "ui_button_magnet")
                        .frame(width: 78, height: 78)
                    Text("x\(bridge.magnetsLeft)")
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .background(.purple, in: Capsule())
                        .offset(y: 6)
                }
            }
            .disabled(bridge.magnetsLeft <= 0 || bridge.outcome != .playing)
            .accessibilityIdentifier("magnetButton")
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 16)
    }

    private func lessonCard(title: String, body: String) -> some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
            Text(body)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
            Button("Got it") {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    bridge.showLesson = false
                }
            }
            .font(.system(size: 16, weight: .heavy, design: .rounded))
        }
        .foregroundStyle(Color(red: 0.32, green: 0.2, blue: 0.1))
        .padding(22)
        .background {
            ArtImage(name: "ui_panel_level_complete")
                .frame(width: 300, height: 200)
        }
        .transition(.scale.combined(with: .opacity))
    }

    private var pausePanel: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 12) {
                Text("Paused")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                Button("Resume") {
                    bridge.paused = false
                    scene?.setPaused(false)
                }
                Button(model.progress.muted ? "Sound Off" : "Sound On") {
                    model.toggleMute()
                }
                Button("Level Map") {
                    model.openMap()
                }
            }
            .font(.system(size: 18, weight: .heavy, design: .rounded))
            .foregroundStyle(Color(red: 0.32, green: 0.2, blue: 0.1))
            .padding(28)
            .background {
                ArtImage(name: "ui_panel_level_complete")
                    .frame(width: 300, height: 220)
            }
        }
    }

    private func resultPanel(won: Bool, stars: Int, coins: Int) -> some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 10) {
                ArtImage(name: won ? "ui_panel_level_complete_decorated" : "ui_panel_level_complete")
                    .frame(width: 300, height: 200)
                    .overlay(alignment: .bottom) {
                        VStack(spacing: 8) {
                            if won {
                                StarRow(filled: stars, size: 26)
                                Text("+\(coins) coins")
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                            } else {
                                Text("Time's up!")
                                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                                Text("Zib still needs those toys.")
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                            }
                        }
                        .foregroundStyle(Color(red: 0.32, green: 0.2, blue: 0.1))
                        .padding(.bottom, 18)
                    }
                HStack(spacing: 12) {
                    Button(won ? "Next" : "Retry") {
                        if won {
                            model.finishWin(level: levelId, stars: stars, coins: coins)
                            model.startLevel(min(LevelGenerator.levelCount, levelId + 1))
                        } else {
                            model.startLevel(levelId)
                        }
                    }
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Color(red: 0.35, green: 0.55, blue: 0.95), in: Capsule())

                    Button("Map") {
                        if won {
                            model.finishWin(level: levelId, stars: stars, coins: coins)
                        }
                        model.openMap()
                    }
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Color.purple, in: Capsule())
                }
            }
        }
        .onAppear {
            if won {
                model.finishWin(level: levelId, stars: stars, coins: coins)
            }
        }
    }

    private var liveStars: Int {
        let ratio = bridge.timeLeft / max(bridge.timerTotal, 1)
        if ratio >= 0.45 { return 3 }
        if ratio >= 0.22 { return 2 }
        return 1
    }

    private func timeString(_ value: Double) -> String {
        let total = max(0, Int(value.rounded(.up)))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    private func start(size: CGSize) {
        guard scene == nil, size.width > 1 else { return }
        Task {
            let level = await model.level(id: levelId)
            await MainActor.run {
                bridge.bind(level: level, coins: model.progress.coins, magnets: 3)
                let made = GameScene(level: level, size: size, bridge: bridge)
                bridge.scene = made
                scene = made
            }
        }
    }
}
