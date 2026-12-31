import SpriteKit
import SwiftUI
import UIKit

struct GamePlayView: View {
    @ObservedObject var model: AppModel
    let levelId: Int
    @StateObject private var bridge = GameBridge()
    @State private var scene: GameScene?

    var body: some View {
        GeometryReader { geo in
            let insets = resolvedInsets(geo.safeAreaInsets)
            ZStack {
                if let scene {
                    SpriteKitContainer(scene: scene)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .ignoresSafeArea()
                        .accessibilityIdentifier("gameCanvas")
                } else {
                    Color(red: 0.42, green: 0.48, blue: 0.58)
                        .ignoresSafeArea()
                }
            }
            .overlay {
                hudScrim(insets: insets)
                    .allowsHitTesting(false)
            }
            .overlay {
                hud(size: geo.size, insets: insets)
            }
            .overlay {
                if bridge.showLesson, let title = bridge.lessonTitle {
                    lessonCard(title: title, body: bridge.lessonBody ?? "", size: geo.size)
                }
            }
            .overlay {
                if bridge.paused && bridge.outcome == .playing {
                    pausePanel(size: geo.size)
                }
            }
            .overlay {
                if case .won(let stars, let coins) = bridge.outcome {
                    resultPanel(won: true, stars: stars, coins: coins, size: geo.size)
                } else if bridge.outcome == .lost {
                    resultPanel(won: false, stars: 0, coins: 0, size: geo.size)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear { start(size: resolvedSize(geo.size)) }
            .task(id: "\(levelId)-\(Int(geo.size.width))x\(Int(geo.size.height))") {
                start(size: resolvedSize(geo.size))
            }
            .onChange(of: geo.size) { _, newSize in
                let size = resolvedSize(newSize)
                start(size: size)
                if size.width > 1, size.height > 1 {
                    scene?.size = size
                }
            }
        }
        .ignoresSafeArea()
    }

    private func hudScrim(insets: EdgeInsets) -> some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [.black.opacity(0.34), .black.opacity(0.12), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: insets.top + 168)
            Spacer(minLength: 0)
            LinearGradient(
                colors: [.clear, .black.opacity(0.22)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: max(insets.bottom, 10) + 92)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func hud(size: CGSize, insets: EdgeInsets) -> some View {
        let compact = size.width < 390
        return VStack(spacing: compact ? 4 : 6) {
            HStack(alignment: .center, spacing: 6) {
                timerPill(compact: compact)
                Spacer(minLength: 4)
                VStack(spacing: 3) {
                    StarRow(filled: liveStars, size: compact ? 18 : 22)
                    progressBar(width: compact ? 92 : 118)
                }
                Spacer(minLength: 4)
                coinPill
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.black.opacity(0.28))
            }
            .padding(.horizontal, 8)

            HStack {
                ZibOrderCard(
                    mood: bridge.mood,
                    order: bridge.order,
                    maxWidth: compact ? 156 : 178,
                    maxHeight: size.height * (compact ? 0.34 : 0.30)
                )
                .accessibilityIdentifier("orderCard")
                Spacer(minLength: 0)
            }
            .padding(.leading, 8)
            .padding(.top, compact ? 6 : 8)

            Spacer(minLength: 0)
            bottomBar(compact: compact)
        }
        .padding(.top, insets.top + 6)
        .padding(.bottom, max(insets.bottom, 10))
    }

    private func timerPill(compact: Bool) -> some View {
        ZStack(alignment: .leading) {
            ArtImage(name: "ui_timer_pill")
                .frame(width: compact ? 112 : 128, height: compact ? 42 : 48)
            Text(timeString(bridge.timeLeft))
                .font(.system(size: compact ? 16 : 18, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.leading, compact ? 46 : 52)
        }
        .accessibilityIdentifier("timerPill")
    }

    private var coinPill: some View {
        CoinPill(coins: model.progress.coins)
    }

    private func progressBar(width: CGFloat) -> some View {
        let total = max(1, bridge.order.reduce(0) { $0 + $1.total })
        let left = bridge.order.reduce(0) { $0 + $1.remaining }
        let filled = CGFloat(total - left) / CGFloat(total)
        return ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.35)).frame(width: width, height: 10)
            Capsule().fill(Color(red: 1, green: 0.35, blue: 0.7)).frame(width: width * filled, height: 10)
        }
    }

    private func bottomBar(compact: Bool) -> some View {
        HStack(alignment: .bottom) {
            Button {
                SoundPlayer.shared.play(.tap)
                scene?.setPaused(true)
                bridge.paused = true
            } label: {
                ArtImage(name: "ui_button_pause")
                    .frame(width: compact ? 60 : 68, height: compact ? 60 : 68)
            }
            .accessibilityIdentifier("pauseButton")

            Spacer()

            Button {
                scene?.useOrderUp()
            } label: {
                ArtImage(name: "ui_button_order_up")
                    .frame(width: compact ? 148 : 168, height: compact ? 68 : 78)
                    .opacity(bridge.orderUpAvailable ? 1 : 0.45)
            }
            .disabled(!bridge.orderUpAvailable || bridge.outcome != .playing)
            .accessibilityIdentifier("orderUpButton")

            Spacer()

            Button {
                scene?.useMagnet()
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    ArtImage(name: "ui_button_magnet_blank")
                        .frame(width: compact ? 68 : 78, height: compact ? 68 : 78)
                    Text("x\(bridge.magnetsLeft)")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.purple.opacity(0.92), in: Capsule())
                        .offset(x: 4, y: 2)
                }
            }
            .disabled(bridge.magnetsLeft <= 0 || bridge.outcome != .playing)
            .accessibilityIdentifier("magnetButton")
        }
        .padding(.horizontal, 14)
    }

    private func lessonCard(title: String, body: String, size: CGSize) -> some View {
        let panelWidth = min(size.width - 36, 332)
        let panelHeight = min(max(size.height * 0.34, 236), 292)
        return ZStack {
            Color.black.opacity(0.28).ignoresSafeArea()
            panelChrome(width: panelWidth, height: panelHeight) {
                VStack(spacing: 10) {
                    Text(title)
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Text(body)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .minimumScaleFactor(0.62)
                        .fixedSize(horizontal: false, vertical: true)
                    PlainKitButton(title: "Got it") {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            bridge.showLesson = false
                        }
                    }
                    .frame(width: min(168, panelWidth - 72), height: 52)
                    .accessibilityIdentifier("lessonGotIt")
                }
                .foregroundStyle(Color(red: 0.32, green: 0.2, blue: 0.1))
            }
        }
        .transition(.scale.combined(with: .opacity))
    }

    private func pausePanel(size: CGSize) -> some View {
        let panelWidth = min(size.width - 36, 320)
        return ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            panelChrome(width: panelWidth, height: 300) {
                VStack(spacing: 10) {
                    Text("Paused")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(red: 0.32, green: 0.2, blue: 0.1))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    PlainKitButton(title: "Resume") {
                        bridge.paused = false
                        scene?.setPaused(false)
                    }
                    .frame(width: panelWidth - 88, height: 50)
                    PlainKitButton(title: model.progress.muted ? "Sound Off" : "Sound On") {
                        model.toggleMute()
                    }
                    .frame(width: panelWidth - 88, height: 50)
                    PlainKitButton(title: "Level Map") {
                        model.openMap()
                    }
                    .frame(width: panelWidth - 88, height: 50)
                }
            }
        }
    }

    private func resultPanel(won: Bool, stars: Int, coins: Int, size: CGSize) -> some View {
        let panelWidth = min(size.width - 36, 320)
        let buttonWidth = min(148, (panelWidth - 16) / 2)
        return ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 14) {
                panelChrome(width: panelWidth, height: 210) {
                    VStack(spacing: 8) {
                        Text(won ? "Level Complete!" : "Time's up!")
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if won {
                            StarRow(filled: stars, size: 34)
                            Text("+\(coins) coins")
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        } else {
                            Text("Zib still needs those toys.")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.7)
                        }
                    }
                    .foregroundStyle(Color(red: 0.32, green: 0.2, blue: 0.1))
                }
                HStack(spacing: 12) {
                    KitButton(title: won ? "Next" : "Retry") {
                        if won {
                            model.finishWin(level: levelId, stars: stars, coins: coins)
                            model.startLevel(min(LevelGenerator.levelCount, levelId + 1))
                        } else {
                            model.startLevel(levelId)
                        }
                    }
                    .frame(width: buttonWidth, height: 68)
                    KitButton(title: "Map") {
                        if won {
                            model.finishWin(level: levelId, stars: stars, coins: coins)
                        }
                        model.openMap()
                    }
                    .frame(width: buttonWidth, height: 68)
                }
            }
        }
        .onAppear {
            if won, !model.isScreenshotRun {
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
        let size = resolvedSize(size)
        guard scene == nil, size.width > 1, size.height > 1 else { return }
        // Build the scene immediately so the playfield is on screen even if a
        // background level task is delayed on a freshly booted simulator.
        let level = LevelGenerator.level(id: levelId)
        bridge.bind(level: level, coins: model.progress.coins, magnets: 3)
        NSLog("CosmoGulp start level %d size=%.0fx%.0f", levelId, size.width, size.height)
        let made = GameScene(level: level, size: size, bridge: bridge)
        bridge.scene = made
        scene = made
        if model.screenshotScreen == "win" {
            bridge.showLesson = false
            bridge.mood = .happy
            bridge.outcome = .won(stars: 2, coins: 124)
        }
        if model.screenshotScreen == "pause" {
            bridge.showLesson = false
            bridge.paused = true
            made.setPaused(true)
        }
        Task { _ = await model.level(id: levelId) }
    }

}

private struct SpriteKitContainer: UIViewRepresentable {
    let scene: SKScene

    func makeUIView(context: Context) -> PlayfieldHost {
        let host = PlayfieldHost()
        host.playfield.pendingScene = scene
        return host
    }

    func updateUIView(_ host: PlayfieldHost, context: Context) {
        host.playfield.pendingScene = scene
        host.playfield.presentIfReady()
    }
}

/// Hosts the Metal playfield in a plain UIView so SwiftUI HUD overlays stay above it.
final class PlayfieldHost: UIView {
    let playfield = PlayfieldView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        backgroundColor = UIColor(red: 0.42, green: 0.48, blue: 0.58, alpha: 1)
        playfield.preferredFramesPerSecond = 120
        playfield.ignoresSiblingOrder = true
        playfield.shouldCullNonVisibleNodes = true
        playfield.isMultipleTouchEnabled = false
        playfield.isOpaque = true
        playfield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(playfield)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        playfield.frame = bounds
        playfield.presentIfReady()
    }
}

/// Presents the scene only after the view is on screen with a real size.
/// Calling `presentScene` from `makeUIView` can stall a freshly created simulator
/// before SwiftUI commits the gameplay frame.
final class PlayfieldView: SKView {
    var pendingScene: SKScene?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        presentIfReady()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        presentIfReady()
    }

    func presentIfReady() {
        guard window != nil, bounds.width > 1, bounds.height > 1, let pendingScene else { return }
        if scene !== pendingScene {
            NSLog("CosmoGulp presentScene %.0fx%.0f", bounds.width, bounds.height)
            presentScene(pendingScene)
        }
        if pendingScene.size != bounds.size {
            pendingScene.size = bounds.size
        }
        isPaused = false
        preferredFramesPerSecond = 120
    }
}

extension GamePlayView {
    fileprivate func panelChrome<Content: View>(width: CGFloat, height: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            Image("ui_panel_level_complete")
                .resizable()
                .interpolation(.high)
                .frame(width: width, height: height)
            content()
                .padding(.horizontal, 28)
                .padding(.vertical, 22)
                .frame(width: width, height: height)
        }
        .frame(width: width, height: height)
        .clipped()
    }
}

extension GamePlayView {
    private func resolvedSize(_ proposed: CGSize) -> CGSize {
        if proposed.width > 1, proposed.height > 1 { return proposed }
        let screen = UIScreen.main.bounds.size
        if screen.width > 1, screen.height > 1 { return screen }
        return proposed
    }

    private func resolvedInsets(_ proposed: EdgeInsets) -> EdgeInsets {
        if proposed.top > 1 || proposed.bottom > 1 { return proposed }
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
        let ui = window?.safeAreaInsets ?? .zero
        return EdgeInsets(top: ui.top, leading: ui.left, bottom: ui.bottom, trailing: ui.right)
    }
}

private struct ZibOrderCard: View {
    let mood: AlienMood
    let order: [OrderProgress]
    let maxWidth: CGFloat
    let maxHeight: CGFloat

    var body: some View {
        let aspect = mood.cardAspect
        let height = min(maxHeight, maxWidth / aspect)
        let width = height * aspect
        ZStack(alignment: .topLeading) {
            ArtImage(name: mood.imageName)
                .frame(width: width, height: height)
            orderContents
                .frame(width: width * mood.cardRect.width, height: height * mood.cardRect.height)
                .offset(x: width * mood.cardRect.minX, y: height * mood.cardRect.minY)
        }
        .frame(width: width, height: height)
    }

    private var orderContents: some View {
        VStack(alignment: .leading, spacing: order.count > 2 ? 1 : 3) {
            ForEach(order) { item in
                HStack(spacing: 4) {
                    ArtImage(name: item.kind.orderIconName)
                        .frame(width: order.count > 2 ? 13 : 16, height: order.count > 2 ? 13 : 16)
                    Text("\(shortLabel(item.kind)) \(item.total - item.remaining)/\(item.total)")
                        .font(.system(size: order.count > 2 ? 9 : 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(red: 0.35, green: 0.22, blue: 0.12))
                        .lineLimit(1)
                        .minimumScaleFactor(0.45)
                        .allowsTightening(true)
                }
            }
            HStack(spacing: 4) {
                ArtImage(name: "icon_order_sock")
                    .frame(width: 12, height: 12)
                Text("HATED!")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundStyle(.red)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .padding(.horizontal, 3)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func shortLabel(_ kind: ToyKind) -> String {
        switch kind {
        case .ballBlue: return "Blue"
        case .ballPink: return "Pink"
        case .ballPurple: return "Purple"
        case .blockBlue: return "Blue"
        case .blockGreen: return "Green"
        case .blockPurple: return "Purple"
        case .blockRed: return "Red"
        case .blockYellow: return "Yellow"
        case .blockTriangle: return "Triangle"
        case .blockArch: return "Arch"
        case .crayonGreen: return "Green"
        case .crayonPink: return "Pink"
        case .crayonPurple: return "Purple"
        case .crayonRed: return "Red"
        case .bed: return "Bed"
        case .chest: return "Chest"
        case .dollhouse: return "House"
        case .rainbow: return "Rainbow"
        default: return kind.displayName
        }
    }
}
