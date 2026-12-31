import AVFoundation
import Foundation

enum SoundCue {
    case eat
    case bigEat
    case sock
    case combo
    case win
    case lose
    case tap
    case magnet
}

final class SoundPlayer {
    static let shared = SoundPlayer()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var buffers: [SoundCue: AVAudioPCMBuffer] = [:]
    private var started = false
    var muted = false

    private init() {
        engine.attach(player)
        let format = AVAudioFormat(standardFormatWithSampleRate: 22_050, channels: 1)!
        engine.connect(player, to: engine.mainMixerNode, format: format)
        buffers[.eat] = tone(format: format, frequency: 620, duration: 0.09, slide: 180, volume: 0.28)
        buffers[.bigEat] = tone(format: format, frequency: 280, duration: 0.16, slide: -80, volume: 0.34)
        buffers[.sock] = tone(format: format, frequency: 180, duration: 0.22, slide: -60, volume: 0.32)
        buffers[.combo] = chord(format: format, frequencies: [523, 659, 784], duration: 0.18, volume: 0.26)
        buffers[.win] = chord(format: format, frequencies: [392, 523, 659, 784], duration: 0.42, volume: 0.30)
        buffers[.lose] = tone(format: format, frequency: 220, duration: 0.36, slide: -90, volume: 0.28)
        buffers[.tap] = tone(format: format, frequency: 880, duration: 0.05, slide: 0, volume: 0.18)
        buffers[.magnet] = tone(format: format, frequency: 440, duration: 0.20, slide: 220, volume: 0.24)
    }

    func startIfNeeded() {
        guard !started else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            player.play()
            started = true
        } catch {
            started = false
        }
    }

    func play(_ cue: SoundCue) {
        guard !muted else { return }
        startIfNeeded()
        guard started, let buffer = buffers[cue] else { return }
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    private func tone(format: AVAudioFormat, frequency: Double, duration: Double, slide: Double, volume: Float) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(duration * format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
        buffer.frameLength = frames
        guard let data = buffer.floatChannelData?[0] else { return nil }
        let rate = format.sampleRate
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            let env = Float(max(0, 1 - t / duration))
            let freq = frequency + slide * (t / duration)
            data[i] = Float(sin(2 * Double.pi * freq * t)) * volume * env
        }
        return buffer
    }

    private func chord(format: AVAudioFormat, frequencies: [Double], duration: Double, volume: Float) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(duration * format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
        buffer.frameLength = frames
        guard let data = buffer.floatChannelData?[0] else { return nil }
        let rate = format.sampleRate
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            let env = Float(max(0, 1 - t / duration))
            var sample = 0.0
            for (index, freq) in frequencies.enumerated() {
                let local = max(0, t - Double(index) * 0.05)
                sample += sin(2 * Double.pi * freq * local)
            }
            data[i] = Float(sample / Double(frequencies.count)) * volume * env
        }
        return buffer
    }
}
