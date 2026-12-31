import SpriteKit
import UIKit

final class GameScene: SKScene {
    private let level: LevelDefinition
    private weak var bridge: GameBridge?

    private let world = SKNode()
    private let hole = SKNode()
    private let cameraNode = SKCameraNode()

    private var toys: [ToySprite] = []
    private var holeRadius: CGFloat = 40
    private var holeTarget = CGPoint.zero
    private var lastTouch: CGPoint?
    private var dragging = false

    private var timeLeft: Double = 0
    private var combo = 0
    private var remaining: [ToyKind: Int] = [:]
    private var finished = false
    private var magnetUntil: TimeInterval = 0
    private var lastUpdate: TimeInterval = 0
    private var moodResetAt: TimeInterval = 0
    private var eatenCount = 0
    private var hudTick = 0

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)

    init(level: LevelDefinition, size: CGSize, bridge: GameBridge) {
        self.level = level
        self.bridge = bridge
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = SKColor(red: 0.18, green: 0.12, blue: 0.28, alpha: 1)
    }

    required init?(coder: NSCoder) { nil }

    override func didMove(to view: SKView) {
        view.preferredFramesPerSecond = 120
        view.isMultipleTouchEnabled = false
        removeAllChildren()
        world.removeAllChildren()
        addChild(world)
        camera = cameraNode
        addChild(cameraNode)

        let bg = SKSpriteNode(imageNamed: level.theme.tallBackgroundName)
        bg.size = CGSize(width: level.mapWidth, height: level.mapHeight)
        bg.position = CGPoint(x: level.mapWidth / 2, y: level.mapHeight / 2)
        bg.zPosition = 0
        world.addChild(bg)

        holeRadius = CGFloat(level.startHoleRadius)
        buildHole()
        hole.position = CGPoint(x: level.mapWidth / 2, y: level.mapHeight * 0.28)
        holeTarget = hole.position
        hole.zPosition = 40
        world.addChild(hole)

        toys = level.toys.map { placed in
            let node = ToySprite(placed: placed)
            node.position = CGPoint(x: placed.x, y: placed.y)
            node.zPosition = 20
            world.addChild(node)
            return node
        }

        remaining = [:]
        for item in level.order { remaining[item.kind] = item.count }
        timeLeft = level.timer
        combo = 0
        finished = false
        eatenCount = 0
        lastUpdate = 0
        lightHaptic.prepare()
        updateCamera(animated: false)
        publishHUD()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        updateCamera(animated: false)
    }

    // MARK: - Touch steering (relative drag, immediate on touch-down)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !finished, bridge?.paused != true, let touch = touches.first else { return }
        dragging = true
        lastTouch = touch.location(in: self)
        // Touch-down is responsive: the hole starts easing toward the finger immediately.
        let worldPoint = touch.location(in: world)
        holeTarget = clamp(worldPoint)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard dragging, !finished, bridge?.paused != true, let touch = touches.first, let last = lastTouch else { return }
        let now = touch.location(in: self)
        let dx = now.x - last.x
        let dy = now.y - last.y
        holeTarget = clamp(CGPoint(x: holeTarget.x + dx, y: holeTarget.y + dy))
        lastTouch = now
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        dragging = false
        lastTouch = nil
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        dragging = false
        lastTouch = nil
    }

    // MARK: - Loop

    override func update(_ currentTime: TimeInterval) {
        if lastUpdate == 0 { lastUpdate = currentTime }
        let dt = min(1.0 / 30.0, currentTime - lastUpdate)
        lastUpdate = currentTime
        guard !finished, bridge?.paused != true else { return }

        timeLeft = max(0, timeLeft - dt)
        if timeLeft <= 0 {
            lose()
            return
        }

        steerHole(dt: dt)
        updateToys(dt: dt, now: currentTime)
        updateCamera(animated: true)
        if currentTime >= moodResetAt {
            Task { @MainActor in
                if self.bridge?.mood == .annoyed || self.bridge?.mood == .happy {
                    self.bridge?.mood = .neutral
                }
            }
        }
        hudTick += 1
        if hudTick % 4 == 0 { publishHUD() }
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        bridge?.paused = paused
    }

    func useMagnet() {
        guard !finished, (bridge?.magnetsLeft ?? 0) > 0 else { return }
        magnetUntil = lastUpdate + 2.6
        Task { @MainActor in
            self.bridge?.magnetsLeft -= 1
        }
        SoundPlayer.shared.play(.magnet)
        lightHaptic.impactOccurred()
    }

    func useOrderUp() {
        guard !finished, bridge?.orderUpAvailable == true else { return }
        timeLeft += 4
        Task { @MainActor in
            self.bridge?.orderUpAvailable = false
        }
        for toy in toys where !toy.consumed && (remaining[toy.placed.kind] ?? 0) > 0 {
            toy.run(.sequence([
                .scale(to: 1.18, duration: 0.12),
                .scale(to: 1.0, duration: 0.12)
            ]))
        }
        SoundPlayer.shared.play(.combo)
        lightHaptic.impactOccurred()
        publishHUD()
    }

    // MARK: - Hole

    private func buildHole() {
        hole.removeAllChildren()
        let diameter = holeRadius * 2.15

        let glow = SKSpriteNode(imageNamed: "hole_outer_glow")
        glow.size = CGSize(width: diameter * 1.35, height: diameter * 1.35)
        glow.zPosition = 0
        glow.alpha = 0.9
        hole.addChild(glow)

        let cosmic = SKSpriteNode(imageNamed: "hole_cosmic")
        cosmic.size = CGSize(width: diameter, height: diameter)
        cosmic.zPosition = 1
        cosmic.run(.repeatForever(.rotate(byAngle: .pi * 2, duration: 3.4)))
        hole.addChild(cosmic)

        let rim = SKSpriteNode(imageNamed: "hole_rim_glow")
        rim.size = CGSize(width: diameter * 1.08, height: diameter * 1.08)
        rim.zPosition = 2
        rim.run(.repeatForever(.rotate(byAngle: -.pi * 2, duration: 5.2)))
        hole.addChild(rim)

        let core = SKSpriteNode(imageNamed: "hole_core")
        core.size = CGSize(width: diameter * 0.42, height: diameter * 0.42)
        core.zPosition = 3
        hole.addChild(core)
    }

    private func resizeHole() {
        let diameter = holeRadius * 2.15
        for case let sprite as SKSpriteNode in hole.children {
            switch sprite.zPosition {
            case 0: sprite.size = CGSize(width: diameter * 1.35, height: diameter * 1.35)
            case 1: sprite.size = CGSize(width: diameter, height: diameter)
            case 2: sprite.size = CGSize(width: diameter * 1.08, height: diameter * 1.08)
            default: sprite.size = CGSize(width: diameter * 0.42, height: diameter * 0.42)
            }
        }
    }

    private func steerHole(dt: TimeInterval) {
        let dx = holeTarget.x - hole.position.x
        let dy = holeTarget.y - hole.position.y
        let dist = hypot(dx, dy)
        if dist > 0.4 {
            let maxStep = CGFloat(GameBalance.holeSpeed) * CGFloat(dt) * 1.35
            let step = min(dist, max(maxStep, dist * 0.22))
            hole.position = CGPoint(
                x: hole.position.x + dx / dist * step,
                y: hole.position.y + dy / dist * step
            )
        }
        hole.position = clamp(hole.position)
    }

    // MARK: - Toys

    private func updateToys(dt: TimeInterval, now: TimeInterval) {
        let magnetOn = now < magnetUntil
        for toy in toys where !toy.consumed && !toy.swallowing {
            let dx = hole.position.x - toy.position.x
            let dy = hole.position.y - toy.position.y
            let dist = hypot(dx, dy)
            let fits = toy.placed.kind.radius <= Double(holeRadius) * GameBalance.eatFit

            if fits {
                let pullRange = holeRadius * (magnetOn ? 3.4 : 1.85)
                if dist < pullRange {
                    let pull = magnetOn ? 0.22 : 0.12
                    toy.position.x += dx * pull
                    toy.position.y += dy * pull
                    toy.zRotation = dx * 0.01
                    toy.setScale(max(0.92, 1 - (pullRange - dist) / pullRange * 0.08))
                } else {
                    toy.zRotation *= 0.86
                    toy.setScale(1)
                }
                if dist < holeRadius * 0.62 {
                    swallow(toy)
                }
            } else if dist < holeRadius + CGFloat(toy.placed.kind.radius) * 0.55 {
                toy.wobbleTime += dt
                toy.zRotation = CGFloat(sin(toy.wobbleTime * 14)) * 0.12
                toy.position.x += CGFloat(sin(toy.wobbleTime * 18)) * 0.4
            } else {
                toy.zRotation *= 0.8
            }
        }
    }

    private func swallow(_ toy: ToySprite) {
        toy.swallowing = true
        toy.zPosition = 35
        let target = hole.position
        let spiral = SKAction.customAction(withDuration: 0.34) { node, elapsed in
            let t = elapsed / 0.34
            let angle = t * .pi * 3
            let radius = (1 - t) * 18
            node.position = CGPoint(
                x: target.x + cos(angle) * radius,
                y: target.y + sin(angle) * radius
            )
            node.zRotation = angle * 0.4
            node.setScale(max(0.05, 1 - t))
            node.alpha = 1 - t * 0.85
        }
        toy.run(.sequence([
            spiral,
            .run { [weak self, weak toy] in
                guard let self, let toy else { return }
                toy.consumed = true
                toy.removeFromParent()
                self.finishEat(toy)
            }
        ]))
        spawnSparkles(at: hole.position)
    }

    private func finishEat(_ toy: ToySprite) {
        let kind = toy.placed.kind
        eatenCount += 1
        holeRadius = CGFloat(GameBalance.grownRadius(current: Double(holeRadius), toy: kind, growth: level.growth))
        resizeHole()

        if kind.isHated {
            timeLeft = max(0, timeLeft - GameBalance.sockPenalty)
            combo = 0
            moodResetAt = lastUpdate + 1.8
            Task { @MainActor in self.bridge?.mood = .annoyed }
            SoundPlayer.shared.play(.sock)
            mediumHaptic.impactOccurred()
            floatText("-5s", color: SKColor(red: 1, green: 0.35, blue: 0.4, alpha: 1), at: hole.position)
            shake(intensity: 7)
        } else if let left = remaining[kind], left > 0 {
            remaining[kind] = left - 1
            combo += 1
            if combo >= 2 {
                timeLeft += Double(combo)
                SoundPlayer.shared.play(.combo)
                showCombo(combo)
            } else {
                SoundPlayer.shared.play(.eat)
            }
            Task { @MainActor in self.bridge?.mood = .happy }
            moodResetAt = lastUpdate + 0.9
            lightHaptic.impactOccurred()
            floatText("+1", color: SKColor(red: 1, green: 0.86, blue: 0.3, alpha: 1), at: hole.position)
            if kind.radius >= 33 { shake(intensity: 5) }
        } else {
            combo = 0
            SoundPlayer.shared.play(kind.radius >= 33 ? .bigEat : .eat)
            lightHaptic.impactOccurred()
            if kind.radius >= 40 { shake(intensity: 6) }
        }

        if remaining.values.allSatisfy({ $0 <= 0 }) {
            win()
        }
        publishHUD()
    }

    // MARK: - Feedback

    private func spawnSparkles(at point: CGPoint) {
        for i in 0..<8 {
            let spark = SKShapeNode(circleOfRadius: CGFloat.random(in: 2.2...4.2))
            spark.fillColor = i.isMultiple(of: 2)
                ? SKColor(red: 1, green: 0.55, blue: 0.95, alpha: 1)
                : SKColor(red: 1, green: 0.9, blue: 0.4, alpha: 1)
            spark.strokeColor = .clear
            spark.position = point
            spark.zPosition = 50
            world.addChild(spark)
            let angle = CGFloat(i) / 8 * .pi * 2
            let dest = CGPoint(x: point.x + cos(angle) * 36, y: point.y + sin(angle) * 36)
            spark.run(.sequence([
                .group([.move(to: dest, duration: 0.28), .fadeOut(withDuration: 0.28)]),
                .removeFromParent()
            ]))
        }
    }

    private func floatText(_ text: String, color: SKColor, at point: CGPoint) {
        let label = SKLabelNode(text: text)
        label.fontName = "AvenirNext-Heavy"
        label.fontSize = 22
        label.fontColor = color
        label.position = CGPoint(x: point.x, y: point.y + holeRadius + 8)
        label.zPosition = 60
        world.addChild(label)
        label.run(.sequence([
            .group([.moveBy(x: 0, y: 34, duration: 0.55), .fadeOut(withDuration: 0.55)]),
            .removeFromParent()
        ]))
    }

    private func showCombo(_ value: Int) {
        let popup = SKSpriteNode(imageNamed: "ui_combo_popup")
        popup.size = CGSize(width: 168, height: 126)
        popup.position = CGPoint(x: hole.position.x, y: hole.position.y + holeRadius + 70)
        popup.zPosition = 70
        popup.setScale(0.4)
        world.addChild(popup)

        let label = SKLabelNode(text: "+\(value) COMBO!")
        label.fontName = "AvenirNext-Heavy"
        label.fontSize = 16
        label.fontColor = .white
        label.position = CGPoint(x: 0, y: -58)
        popup.addChild(label)

        popup.run(.sequence([
            .group([.scale(to: 1, duration: 0.16), .fadeIn(withDuration: 0.1)]),
            .wait(forDuration: 0.45),
            .group([.moveBy(x: 0, y: 24, duration: 0.25), .fadeOut(withDuration: 0.25)]),
            .removeFromParent()
        ]))
    }

    private func shake(intensity: CGFloat) {
        let shake = SKAction.sequence([
            .moveBy(x: intensity, y: -intensity * 0.4, duration: 0.03),
            .moveBy(x: -intensity * 1.6, y: intensity * 0.6, duration: 0.04),
            .moveBy(x: intensity * 0.8, y: -intensity * 0.2, duration: 0.03),
            .moveBy(x: -intensity * 0.2, y: 0, duration: 0.03)
        ])
        cameraNode.run(shake)
    }

    // MARK: - Camera / end

    private func updateCamera(animated: Bool) {
        let viewW = size.width
        let viewH = size.height
        guard viewW > 1, viewH > 1 else { return }
        let grown = max(0, Double(holeRadius) - level.startHoleRadius)
        let zoom = 1.0 + min(0.22, grown / 180)
        cameraNode.setScale(zoom)

        let halfW = viewW * zoom / 2
        let halfH = viewH * zoom / 2
        var x = hole.position.x
        var y = hole.position.y
        if level.mapWidth > halfW * 2 {
            x = min(max(x, halfW), level.mapWidth - halfW)
        } else {
            x = level.mapWidth / 2
        }
        if level.mapHeight > halfH * 2 {
            y = min(max(y, halfH), level.mapHeight - halfH)
        } else {
            y = level.mapHeight / 2
        }
        let target = CGPoint(x: x, y: y)
        if animated {
            cameraNode.position = CGPoint(
                x: cameraNode.position.x + (target.x - cameraNode.position.x) * 0.18,
                y: cameraNode.position.y + (target.y - cameraNode.position.y) * 0.18
            )
        } else {
            cameraNode.position = target
        }
    }

    private func clamp(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: min(max(point.x, holeRadius * 0.4), level.mapWidth - holeRadius * 0.4),
            y: min(max(point.y, holeRadius * 0.4), level.mapHeight - holeRadius * 0.4)
        )
    }

    private func win() {
        guard !finished else { return }
        finished = true
        let ratio = timeLeft / max(level.timer, 1)
        let stars = ratio >= 0.45 ? 3 : (ratio >= 0.22 ? 2 : 1)
        let coins = 40 * stars + level.id
        SoundPlayer.shared.play(.win)
        mediumHaptic.impactOccurred()
        Task { @MainActor in
            self.bridge?.mood = .happy
            self.bridge?.outcome = .won(stars: stars, coins: coins)
        }
    }

    private func lose() {
        guard !finished else { return }
        finished = true
        SoundPlayer.shared.play(.lose)
        Task { @MainActor in
            self.bridge?.mood = .annoyed
            self.bridge?.outcome = .lost
        }
    }

    private func publishHUD() {
        let snapshotOrder = level.order.map {
            OrderProgress(kind: $0.kind, remaining: remaining[$0.kind] ?? 0, total: $0.count)
        }
        let time = timeLeft
        let comboValue = combo
        Task { @MainActor in
            self.bridge?.timeLeft = time
            self.bridge?.order = snapshotOrder
            self.bridge?.combo = comboValue
        }
    }
}

private final class ToySprite: SKSpriteNode {
    let placed: PlacedToy
    var consumed = false
    var swallowing = false
    var wobbleTime: TimeInterval = 0

    init(placed: PlacedToy) {
        self.placed = placed
        let texture = SKTexture(imageNamed: placed.kind.rawValue)
        let side = CGFloat(placed.kind.radius) * 2.35
        super.init(texture: texture, color: .clear, size: CGSize(width: side, height: side))
        name = placed.kind.rawValue
    }

    required init?(coder: NSCoder) { nil }
}
