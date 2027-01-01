import SpriteKit
import UIKit

final class GameScene: SKScene {
    private let level: LevelDefinition
    private weak var bridge: GameBridge?

    private let world = SKNode()
    private let hole = SKNode()
    private let cameraNode = SKCameraNode()
    private let backdrop = SKSpriteNode()

    private var toys: [ToySprite] = []
    private var unit: CGFloat = 1
    private var mapWidth: CGFloat = 390
    private var mapHeight: CGFloat = 860
    private var holeRadius: CGFloat = 40
    private var holeTarget = CGPoint.zero
    private var holeVelocity = CGVector.zero
    /// Finger location in the SKView, in points. Reprojected every frame so camera motion cannot pull the hole off the thumb.
    private var followFingerView: CGPoint?
    /// Hole position relative to the finger, in view points. UIKit y grows downward, so a lift above the thumb is negative.
    private var followOffsetView = CGPoint.zero
    private var dragging = false
    private let fingerLiftPoints: CGFloat = 100

    private var timeLeft: Double = 0
    private var combo = 0
    private var remaining: [ToyKind: Int] = [:]
    private var waveIndex = 0
    private var sizeTier = 0
    private var cameraZoom: CGFloat = 1
    private var finished = false
    private var magnetUntil: TimeInterval = 0
    private var lastUpdate: TimeInterval = 0
    private var moodResetAt: TimeInterval = 0
    private var eatenCount = 0
    private var hudClock: TimeInterval = 0
    private var shakeTime: CGFloat = 0
    private var shakeAmp: CGFloat = 0
    private var cameraFocus = CGPoint.zero
    private var cameraVelocity = CGVector.zero
    private var cameraZoomVelocity: CGFloat = 0
    private var built = false
    private var autoplay = false
    private var autoplayTargetId: Int?

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)

    init(level: LevelDefinition, size: CGSize, bridge: GameBridge) {
        self.level = level
        self.bridge = bridge
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = SKColor(red: 0.42, green: 0.48, blue: 0.58, alpha: 1)
        anchorPoint = .zero
    }

    required init?(coder: NSCoder) { nil }

    override func didMove(to view: SKView) {
        view.preferredFramesPerSecond = 120
        view.isMultipleTouchEnabled = false
        view.ignoresSiblingOrder = true
        view.shouldCullNonVisibleNodes = true
        if size.width < 2 || size.height < 2 {
            size = view.bounds.size
        }
        NSLog("CosmoGulp didMove size=%.0fx%.0f view=%.0fx%.0f", size.width, size.height, view.bounds.width, view.bounds.height)
        rebuildWorld()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        guard size.width > 2, size.height > 2 else { return }
        let resized = abs(size.width - oldSize.width) > 1 || abs(size.height - oldSize.height) > 1
        if !built || (resized && eatenCount == 0 && !finished) {
            rebuildWorld()
        } else {
            updateCamera(dt: 1, snap: true)
        }
    }

    // MARK: - Touch steering (direct follow, hole stays above the finger)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !finished, bridge?.paused != true, let touch = touches.first, let view else { return }
        let finger = latestFinger(touch, event: event, in: view)
        dragging = true
        followFingerView = finger
        // Keep the hole where it is on touch-down so it does not jump under the thumb.
        let holeView = convertPoint(toView: hole.position)
        followOffsetView = CGPoint(x: holeView.x - finger.x, y: holeView.y - finger.y)
        holeTarget = hole.position
        holeVelocity = .zero
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard dragging, !finished, bridge?.paused != true, let touch = touches.first, let view else { return }
        followFingerView = latestFinger(touch, event: event, in: view)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        dragging = false
        followFingerView = nil
        holeVelocity = .zero
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        dragging = false
        followFingerView = nil
        holeVelocity = .zero
    }

    private func latestFinger(_ touch: UITouch, event: UIEvent?, in view: SKView) -> CGPoint {
        let latest = event?.coalescedTouches(for: touch)?.last ?? touch
        return latest.preciseLocation(in: view)
    }

    // MARK: - Loop

    override func update(_ currentTime: TimeInterval) {
        if lastUpdate == 0 { lastUpdate = currentTime }
        let raw = currentTime - lastUpdate
        lastUpdate = currentTime
        let dt = min(1.0 / 20.0, max(1.0 / 240.0, raw))
        guard built, !finished, bridge?.paused != true else { return }

        timeLeft = max(0, timeLeft - dt)
        if timeLeft <= 0 {
            lose()
            return
        }

        // Follow uses the real frame time so a hitch still catches the finger within the smoothing window.
        if autoplay {
            driveAutoplay(dt: dt)
        } else {
            followHole(dt: min(0.1, max(1.0 / 240.0, raw)))
        }
        updateToys(dt: dt, now: currentTime)
        hideToysUnderHUD()
        updateCamera(dt: dt, snap: false)
        if currentTime >= moodResetAt {
            Task { @MainActor in
                if self.bridge?.mood == .annoyed || self.bridge?.mood == .happy {
                    self.bridge?.mood = .neutral
                }
            }
        }
        hudClock += dt
        if hudClock >= 0.1 {
            hudClock = 0
            publishHUD()
        }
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
            toy.pulse()
        }
        SoundPlayer.shared.play(.combo)
        lightHaptic.impactOccurred()
        publishHUD()
    }

    // MARK: - World

    private func rebuildWorld() {
        let previousHole = (built && eatenCount > 0) ? hole.position : nil
        let previousTarget = (built && eatenCount > 0) ? holeTarget : nil
        removeAllChildren()
        world.removeAllChildren()
        hole.removeAllChildren()
        addChild(world)
        camera = cameraNode
        addChild(cameraNode)

        layoutScale()
        let args = ProcessInfo.processInfo.arguments
        autoplay = args.contains("-autoplay") || args.contains("-autoplayLevel")

        backdrop.texture = SKTexture(imageNamed: level.theme.tallBackgroundName)
        backdrop.color = SKColor(white: 0.58, alpha: 1)
        backdrop.colorBlendFactor = 0.58
        backdrop.size = CGSize(width: mapWidth * 1.18, height: mapHeight * 1.08)
        backdrop.position = CGPoint(x: mapWidth / 2, y: mapHeight / 2)
        backdrop.zPosition = 0
        world.addChild(backdrop)

        let calm = SKSpriteNode(color: SKColor(red: 0.05, green: 0.05, blue: 0.09, alpha: 0.40), size: backdrop.size)
        calm.position = backdrop.position
        calm.zPosition = 1
        world.addChild(calm)

        holeRadius = CGFloat(level.startHoleRadius) * unit
        buildHole()
        let start = CGPoint(x: mapWidth / 2, y: mapHeight * 0.28)
        hole.position = previousHole.map(clamp) ?? start
        holeTarget = previousTarget.map(clamp) ?? hole.position
        holeVelocity = .zero
        hole.zPosition = 40
        world.addChild(hole)

        toys = level.toys.map { placed in
            let node = ToySprite(placed: placed, unit: unit, ordered: false)
            node.position = CGPoint(x: CGFloat(placed.x) * unit, y: CGFloat(placed.y) * unit)
            node.zPosition = 20
            world.addChild(node)
            return node
        }

        if !built {
            waveIndex = 0
            loadWave(0)
            timeLeft = level.timer
            combo = 0
            finished = false
            eatenCount = 0
            sizeTier = GameBalance.sizeTier(for: Double(holeRadius / max(unit, 0.01)))
            cameraZoom = 1
            cameraVelocity = .zero
            cameraZoomVelocity = 0
            lastUpdate = 0
            lightHaptic.prepare()
        }
        built = true
        refreshOrderedGlow()
        updateCamera(dt: 1, snap: true)
        publishHUD()
    }

    private func layoutScale() {
        let viewW = max(size.width, 1)
        let viewH = max(size.height, 1)
        // Frame a readable window around the hole. Larger rooms scroll; they must not shrink the hole.
        var scale = (viewW * 1.02) / CGFloat(GameBalance.framedMapWidth)
        let framedHeight = CGFloat(GameBalance.baseMapHeight)
        if framedHeight * scale < viewH * 0.92 {
            scale = (viewH * 0.92) / framedHeight
        }
        unit = scale
        mapWidth = CGFloat(level.mapWidth) * unit
        mapHeight = CGFloat(level.mapHeight) * unit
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

    private func followHole(dt: TimeInterval) {
        guard dragging, let finger = followFingerView, view != nil else { return }

        // UIKit y grows downward, so the hole sits fingerLiftPoints above the thumb.
        let desiredOffset = CGPoint(x: 0, y: -fingerLiftPoints)
        // Settle onto the fixed lift quickly, without a touch-down teleport.
        let settle = CGFloat(1 - exp(-dt / 0.028))
        followOffsetView.x += (desiredOffset.x - followOffsetView.x) * settle
        followOffsetView.y += (desiredOffset.y - followOffsetView.y) * settle

        let targetView = CGPoint(
            x: finger.x + followOffsetView.x,
            y: finger.y + followOffsetView.y
        )
        holeTarget = clamp(convertPoint(fromView: targetView))

        // Light smoothing only: about 95% caught up within 70 ms, with no speed cap.
        let catchUp = CGFloat(1 - exp(-dt / 0.022))
        hole.position = clamp(CGPoint(
            x: hole.position.x + (holeTarget.x - hole.position.x) * catchUp,
            y: hole.position.y + (holeTarget.y - hole.position.y) * catchUp
        ))
        holeVelocity = .zero
    }

    // MARK: - Toys

    private func updateToys(dt: TimeInterval, now: TimeInterval) {
        let magnetOn = now < magnetUntil
        let step = CGFloat(dt)
        for toy in toys where !toy.consumed && !toy.swallowing {
            let dx = hole.position.x - toy.position.x
            let dy = hole.position.y - toy.position.y
            let dist = hypot(dx, dy)
            let toyRadius = CGFloat(toy.placed.kind.radius) * unit
            let fits = toy.placed.kind.radius <= Double(holeRadius / unit) * GameBalance.eatFit

            if fits && isLocked(toy.placed.kind) {
                toy.wobbleTime += dt
                toy.zRotation = CGFloat(sin(toy.wobbleTime * 14)) * 0.12
            } else if fits {
                let pullRange = holeRadius * (magnetOn ? 3.4 : 1.85)
                if dist < pullRange, dist > 0.1 {
                    let rate: CGFloat = magnetOn ? 7.5 : 4.2
                    let pull = 1 - exp(-rate * step)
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
            } else if dist < holeRadius + toyRadius * 0.55 {
                toy.wobbleTime += dt
                toy.zRotation = CGFloat(sin(toy.wobbleTime * 14)) * 0.12
            } else {
                toy.zRotation *= 0.8
            }
        }
    }

    private func swallow(_ toy: ToySprite) {
        toy.swallowing = true
        toy.zPosition = 35
        toy.removeAction(forKey: "orderedBounce")
        let target = hole.position
        let start = toy.position
        let spiral = SKAction.customAction(withDuration: 0.34) { node, elapsed in
            let t = CGFloat(elapsed / 0.34)
            let angle = t * .pi * 3
            let radius = (1 - t) * 18
            let swirl = radius * (1 - t)
            let x = start.x + (target.x - start.x) * t + cos(angle) * swirl
            let y = start.y + (target.y - start.y) * t + sin(angle) * swirl
            node.position = CGPoint(x: x, y: y)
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
        let grown = GameBalance.grownRadius(current: Double(holeRadius / unit), toy: kind, growth: level.growth)
        holeRadius = CGFloat(grown) * unit
        resizeHole()
        hole.position = clamp(hole.position)
        holeTarget = clamp(holeTarget)
        noteSizeTier()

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

        refreshOrderedGlow()
        if remaining.values.allSatisfy({ $0 <= 0 }) {
            if waveIndex + 1 < level.waves.count {
                advanceWave()
            } else {
                win()
            }
        }
        publishHUD()
    }

    private func loadWave(_ index: Int) {
        remaining = [:]
        guard level.waves.indices.contains(index) else { return }
        for item in level.waves[index] {
            remaining[item.kind, default: 0] += item.count
        }
    }

    private func advanceWave() {
        waveIndex += 1
        loadWave(waveIndex)
        combo = 0
        refreshOrderedGlow()
        floatText("Next order!", color: SKColor(red: 1, green: 0.86, blue: 0.3, alpha: 1), at: hole.position)
        Task { @MainActor in
            self.bridge?.mood = .happy
        }
        moodResetAt = lastUpdate + 1.2
        mediumHaptic.impactOccurred()
    }

    /// Future-wave toys stay locked until that order is showing, so a later wave cannot be eaten early.
    private func isLocked(_ kind: ToyKind) -> Bool {
        guard (remaining[kind] ?? 0) <= 0 else { return false }
        let later = level.waves.suffix(from: min(waveIndex + 1, level.waves.count))
        return later.contains { wave in wave.contains { $0.kind == kind } }
    }

    private func noteSizeTier() {
        let tier = GameBalance.sizeTier(for: Double(holeRadius / max(unit, 0.01)))
        guard tier > sizeTier else { return }
        sizeTier = tier
        hole.run(.sequence([
            .scale(to: 1.22, duration: 0.12),
            .scale(to: 1.0, duration: 0.16)
        ]))
        floatText(tier == 1 ? "Medium!" : "Large!", color: SKColor(red: 0.55, green: 0.95, blue: 1, alpha: 1), at: hole.position)
        mediumHaptic.impactOccurred()
        shake(intensity: 6)
    }

    /// SpriteKit can composite above the HUD window, so toys that scroll into the HUD bands are hidden.
    private func hideToysUnderHUD() {
        guard let view else { return }
        let topBand = view.bounds.height * 0.18
        let bottomBand = view.bounds.height - 128
        let cardWidth = view.bounds.width * 0.48
        let cardBottom = view.bounds.height * 0.42
        for toy in toys where !toy.consumed && !toy.swallowing {
            let point = convertPoint(toView: toy.position)
            let underTop = point.y < topBand
            let underCard = point.x < cardWidth && point.y < cardBottom
            let underBottom = point.y > bottomBand
            toy.alpha = (underTop || underCard || underBottom) ? 0 : 1
        }
    }

    private func refreshOrderedGlow() {
        for toy in toys where !toy.consumed {
            toy.setOrdered((remaining[toy.placed.kind] ?? 0) > 0)
        }
    }

    private func cleanedRatio() -> Double {
        let total = max(1, level.cleanableToyCount)
        let eaten = toys.filter { $0.consumed && !$0.placed.kind.isHated }.count
        return Double(eaten) / Double(total)
    }

    // MARK: - Feedback

    private func spawnSparkles(at point: CGPoint) {
        for i in 0..<6 {
            let spark = SKSpriteNode(color: i.isMultiple(of: 2)
                ? SKColor(red: 1, green: 0.55, blue: 0.95, alpha: 1)
                : SKColor(red: 1, green: 0.9, blue: 0.4, alpha: 1), size: CGSize(width: 6, height: 6))
            spark.position = point
            spark.zPosition = 50
            world.addChild(spark)
            let angle = CGFloat(i) / 6 * .pi * 2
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
        shakeAmp = intensity
        shakeTime = 0.16
    }

    // MARK: - Camera / end

    private func updateCamera(dt: TimeInterval, snap: Bool) {
        let viewW = size.width
        let viewH = size.height
        guard viewW > 1, viewH > 1 else { return }

        let tier = GameBalance.sizeTier(for: Double(holeRadius / max(unit, 0.01)))
        // Start framed on the hole. Zoom out only after the hole grows into a larger tier.
        var targetZoom = 1.0 + CGFloat(tier) * 0.10
        // Never zoom out far enough to reveal anything beside the padded backdrop.
        let maxZoom = min(mapWidth / viewW, mapHeight / viewH) * 0.98
        targetZoom = min(targetZoom, max(1, maxZoom))
        if snap {
            cameraZoom = targetZoom
            cameraZoomVelocity = 0
        } else {
            cameraZoom = smoothDamp(
                current: cameraZoom,
                target: targetZoom,
                velocity: &cameraZoomVelocity,
                smoothTime: 0.46,
                maxSpeed: 0.55,
                dt: CGFloat(dt)
            )
        }
        let zoom = cameraZoom
        cameraNode.setScale(zoom)

        let halfW = viewW * zoom / 2
        let halfH = viewH * zoom / 2
        // Dead zone is the middle 45% of the screen. The camera stays put inside it.
        let deadHalfW = halfW * 0.45
        let deadHalfH = halfH * 0.45
        let edgeBandW = halfW * 0.16
        let edgeBandH = halfH * 0.16

        var targetX = deadZoneTarget(hole: hole.position.x, camera: cameraFocus.x, deadHalf: deadHalfW)
        var targetY = deadZoneTarget(hole: hole.position.y, camera: cameraFocus.y, deadHalf: deadHalfH)
        targetX = clampedCameraAxis(targetX, half: halfW, map: mapWidth)
        targetY = clampedCameraAxis(targetY, half: halfH, map: mapHeight)

        let nearEdge = abs(hole.position.x - cameraFocus.x) > halfW - edgeBandW
            || abs(hole.position.y - cameraFocus.y) > halfH - edgeBandH
        // Calm follow normally. Speed up only when the hole is about to leave the screen.
        let smoothTime: CGFloat = nearEdge ? 0.22 : 0.44
        let maxSpeed: CGFloat = nearEdge ? 540 : 240

        if snap {
            cameraFocus = CGPoint(x: targetX, y: targetY)
            cameraVelocity = .zero
        } else {
            var vx = cameraVelocity.dx
            var vy = cameraVelocity.dy
            let step = CGFloat(dt)
            cameraFocus = CGPoint(
                x: smoothDamp(current: cameraFocus.x, target: targetX, velocity: &vx, smoothTime: smoothTime, maxSpeed: maxSpeed, dt: step),
                y: smoothDamp(current: cameraFocus.y, target: targetY, velocity: &vy, smoothTime: smoothTime, maxSpeed: maxSpeed, dt: step)
            )
            cameraVelocity = CGVector(dx: vx, dy: vy)
        }

        cameraFocus = keepHoleVisible(cameraFocus, halfW: halfW, halfH: halfH)
        cameraFocus.x = clampedCameraAxis(cameraFocus.x, half: halfW, map: mapWidth)
        cameraFocus.y = clampedCameraAxis(cameraFocus.y, half: halfH, map: mapHeight)
        // Map clamping must not push the hole off screen.
        cameraFocus = keepHoleVisible(cameraFocus, halfW: halfW, halfH: halfH)

        var shown = cameraFocus
        if shakeTime > 0 {
            shakeTime -= CGFloat(dt)
            let falloff = max(0, shakeTime / 0.16)
            let wobble = sin(shakeTime * 70) * shakeAmp * falloff
            shown.x += wobble
            shown.y += wobble * 0.35
        }
        cameraNode.position = shown
    }

    private func deadZoneTarget(hole: CGFloat, camera: CGFloat, deadHalf: CGFloat) -> CGFloat {
        let delta = hole - camera
        if abs(delta) <= deadHalf { return camera }
        return hole - (delta > 0 ? deadHalf : -deadHalf)
    }

    private func clampedCameraAxis(_ value: CGFloat, half: CGFloat, map: CGFloat) -> CGFloat {
        if map > half * 2 {
            return min(max(value, half), map - half)
        }
        return map / 2
    }

    /// Keep the hole fully on screen even when it has run ahead of the camera.
    private func keepHoleVisible(_ camera: CGPoint, halfW: CGFloat, halfH: CGFloat) -> CGPoint {
        let margin = holeRadius + 10
        var x = camera.x
        var y = camera.y
        let minX = x - halfW + margin
        let maxX = x + halfW - margin
        let minY = y - halfH + margin
        let maxY = y + halfH - margin
        if hole.position.x < minX { x = hole.position.x - halfW + margin }
        if hole.position.x > maxX { x = hole.position.x + halfW - margin }
        if hole.position.y < minY { y = hole.position.y - halfH + margin }
        if hole.position.y > maxY { y = hole.position.y + halfH - margin }
        return CGPoint(x: x, y: y)
    }

    /// Critically damped follow. It eases in without overshooting or jittering.
    private func smoothDamp(
        current: CGFloat,
        target: CGFloat,
        velocity: inout CGFloat,
        smoothTime: CGFloat,
        maxSpeed: CGFloat,
        dt: CGFloat
    ) -> CGFloat {
        let time = max(0.0001, smoothTime)
        let omega = 2 / time
        let x = omega * dt
        let exp = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
        var change = current - target
        let originalTarget = target
        let maxChange = maxSpeed * time
        change = min(max(change, -maxChange), maxChange)
        let adjustedTarget = current - change
        let temp = (velocity + omega * change) * dt
        velocity = (velocity - omega * temp) * exp
        var output = adjustedTarget + (change + temp) * exp
        if (originalTarget - current > 0) == (output > originalTarget) {
            output = originalTarget
            velocity = 0
        }
        return output
    }

    private func clamp(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: min(max(point.x, holeRadius * 0.4), mapWidth - holeRadius * 0.4),
            y: min(max(point.y, holeRadius * 0.4), mapHeight - holeRadius * 0.4)
        )
    }

    private func win() {
        guard !finished else { return }
        finished = true
        let stars = GameBalance.stars(timeLeft: timeLeft, timer: level.timer, cleaned: cleanedRatio())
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
        let wave = level.waves.indices.contains(waveIndex) ? level.waves[waveIndex] : []
        let snapshotOrder = wave.map {
            OrderProgress(kind: $0.kind, remaining: remaining[$0.kind] ?? 0, total: $0.count)
        }
        let time = timeLeft
        let comboValue = combo
        let waveNow = waveIndex
        let waves = level.waves.count
        let cleaned = cleanedRatio()
        Task { @MainActor in
            self.bridge?.timeLeft = time
            self.bridge?.order = snapshotOrder
            self.bridge?.combo = comboValue
            self.bridge?.waveIndex = waveNow
            self.bridge?.waveCount = waves
            self.bridge?.cleanedRatio = cleaned
            self.bridge?.eatenCount = self.eatenCount
            self.bridge?.holeRadius = Double(self.holeRadius / max(self.unit, 0.01))
            self.bridge?.holeViewX = Double(self.convertPoint(toView: self.hole.position).x)
            self.bridge?.holeWorldX = Double(self.hole.position.x)
        }
    }

    /// Debug autoplay used by the simulator playtest. Steers toward the nearest toy the hole can eat.
    private func driveAutoplay(dt: TimeInterval) {
        let radius = Double(holeRadius / max(unit, 0.01))
        let candidates = toys.filter { toy in
            guard !toy.consumed && !toy.swallowing else { return false }
            guard !toy.placed.kind.isHated else { return false }
            guard GameBalance.canEat(holeRadius: radius, toy: toy.placed.kind) else { return false }
            return !isLocked(toy.placed.kind)
        }
        let ordered = candidates.filter { (remaining[$0.placed.kind] ?? 0) > 0 }
        let pool = ordered.isEmpty ? candidates : ordered
        guard let target = pool.min(by: { a, b in
            hypot(a.position.x - hole.position.x, a.position.y - hole.position.y)
                < hypot(b.position.x - hole.position.x, b.position.y - hole.position.y)
        }) else { return }

        autoplayTargetId = target.placed.id
        let dx = target.position.x - hole.position.x
        let dy = target.position.y - hole.position.y
        let dist = hypot(dx, dy)
        let speed = CGFloat(GameBalance.playSpeed) * unit * 1.8
        if dist > 1 {
            let step = min(dist, speed * CGFloat(dt))
            hole.position = clamp(CGPoint(
                x: hole.position.x + dx / dist * step,
                y: hole.position.y + dy / dist * step
            ))
            holeTarget = hole.position
        }
    }
}

private final class ToySprite: SKNode {
    let placed: PlacedToy
    var consumed = false
    var swallowing = false
    var wobbleTime: TimeInterval = 0

    private let art = SKNode()
    private let glow = SKShapeNode(circleOfRadius: 10)
    private var ordered = false

    init(placed: PlacedToy, unit: CGFloat, ordered: Bool) {
        self.placed = placed
        super.init()
        name = placed.kind.rawValue

        let side = CGFloat(placed.kind.radius) * 2.95 * unit
        let shadow = SKShapeNode(ellipseOf: CGSize(width: side * 0.78, height: side * 0.30))
        shadow.fillColor = SKColor(white: 0, alpha: 0.40)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -side * 0.36)
        shadow.zPosition = 0
        addChild(shadow)

        glow.fillColor = SKColor(red: 1, green: 0.92, blue: 0.45, alpha: 0.0)
        glow.strokeColor = SKColor(red: 1, green: 0.95, blue: 0.55, alpha: 0.0)
        glow.lineWidth = 2
        glow.glowWidth = 4
        glow.zPosition = 1
        addChild(glow)

        let rim = SKSpriteNode(imageNamed: placed.kind.rawValue)
        rim.size = CGSize(width: side * 1.10, height: side * 1.10)
        rim.color = .white
        rim.colorBlendFactor = 0.78
        rim.alpha = 0.62
        rim.zPosition = 2
        art.addChild(rim)

        let sprite = SKSpriteNode(imageNamed: placed.kind.rawValue)
        sprite.size = CGSize(width: side, height: side)
        sprite.zPosition = 3
        art.addChild(sprite)

        art.zPosition = 2
        addChild(art)
        glow.path = CGPath(ellipseIn: CGRect(x: -side * 0.52, y: -side * 0.52, width: side * 1.04, height: side * 1.04), transform: nil)
        setOrdered(ordered)
    }

    required init?(coder: NSCoder) { nil }

    func setOrdered(_ on: Bool) {
        ordered = on
        glow.fillColor = SKColor(red: 1, green: 0.9, blue: 0.35, alpha: on ? 0.16 : 0)
        glow.strokeColor = SKColor(red: 1, green: 0.95, blue: 0.6, alpha: on ? 0.7 : 0)
        if on {
            if art.action(forKey: "orderedBounce") == nil {
                let bounce = SKAction.sequence([
                    .moveBy(x: 0, y: 3.5, duration: 0.42),
                    .moveBy(x: 0, y: -3.5, duration: 0.42)
                ])
                bounce.timingMode = .easeInEaseOut
                art.run(.repeatForever(bounce), withKey: "orderedBounce")
            }
        } else {
            art.removeAction(forKey: "orderedBounce")
            art.position = .zero
        }
    }

    func pulse() {
        art.run(.sequence([
            .scale(to: 1.16, duration: 0.12),
            .scale(to: 1.0, duration: 0.12)
        ]))
    }
}
