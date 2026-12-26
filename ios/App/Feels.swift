import AVFoundation
import UIKit

enum Chime: CaseIterable {
    case taken, skip, snooze, whoosh, night, tick

    fileprivate var samples: [Double] {
        switch self {
        case .taken: Synth.mix((0, Synth.tone(660, 0.35, 0.05)), (0.09, Synth.tone(990, 0.4, 0.04)))
        case .skip: Synth.tone(330, to: 280, 0.12, 0.04)
        case .snooze: Synth.mix((0, Synth.tone(1200, 0.04, 0.022)), (0.09, Synth.tone(1200, 0.04, 0.022)))
        case .whoosh: Synth.sweep(500, 0.28, 0.022)
        case .night: Synth.mix((0, Synth.tone(392, 1.1, 0.032)), (0.14, Synth.tone(587, 1.2, 0.022)))
        case .tick: Synth.tone(1800, 0.02, 0.012)
        }
    }
}

private enum Synth {
    static let rate = 44_100.0

    static func envelope(_ t: Double, _ dur: Double, _ attack: Double, _ gain: Double) -> Double {
        let floor = 0.0001
        return t < attack ? floor * pow(gain / floor, t / attack) : gain * pow(floor / gain, (t - attack) / (dur - attack))
    }

    static func tone(_ freq: Double, to: Double? = nil, _ dur: Double, _ gain: Double) -> [Double] {
        var phase = 0.0
        return (0..<Int(dur * rate)).map { i in
            let t = Double(i) / rate
            phase += 2 * .pi * freq * pow((to ?? freq) / freq, t / dur) / rate
            return sin(phase) * envelope(t, dur, 0.01, gain)
        }
    }

    static func sweep(_ freq: Double, _ dur: Double, _ gain: Double) -> [Double] {
        var (x1, x2, y1, y2) = (0.0, 0.0, 0.0, 0.0)
        return (0..<Int(dur * rate)).map { i in
            let t = Double(i) / rate
            let w = 2 * .pi * freq * pow(2.2, t / dur) / rate
            let alpha = sin(w) / 1.4
            let x = Double.random(in: -1...1)
            let y = (alpha * (x - x2) + 2 * cos(w) * y1 - (1 - alpha) * y2) / (1 + alpha)
            (x2, x1, y2, y1) = (x1, x, y1, y)
            return y * envelope(t, dur, dur * 0.4, gain)
        }
    }

    static func mix(_ parts: (at: Double, samples: [Double])...) -> [Double] {
        var out = [Double](repeating: 0, count: parts.map { Int($0.at * rate) + $0.samples.count }.max() ?? 0)
        for (at, samples) in parts { for (i, s) in samples.enumerated() { out[Int(at * rate) + i] += s } }
        return out
    }

    static func wav(_ samples: [Double]) -> Data {
        var d = Data()
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let bytes = UInt32(samples.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); put(36 + bytes)
        d.append(contentsOf: Array("WAVEfmt ".utf8)); put(UInt32(16)); put(UInt16(1)); put(UInt16(1))
        put(UInt32(rate)); put(UInt32(rate) * 2); put(UInt16(2)); put(UInt16(16))
        d.append(contentsOf: Array("data".utf8)); put(bytes)
        for s in samples { put(Int16(max(-1, min(1, s * 2.4)) * 32_767)) }
        return d
    }
}

@MainActor
enum Feels {
    private static var players: [Chime: AVAudioPlayer] = [:]
    private static let notify = UINotificationFeedbackGenerator()
    private static let select = UISelectionFeedbackGenerator()
    private static let soft = UIImpactFeedbackGenerator(style: .soft)

    static func tap() { soft.impactOccurred() }
    static func tick() { select.selectionChanged() }
    static func success() { notify.notificationOccurred(.success) }
    static func warn() { notify.notificationOccurred(.warning) }

    static func sound(_ c: Chime) {
        guard Store.shared.settings.sound else { return }
        if players.isEmpty { try? AVAudioSession.sharedInstance().setCategory(.ambient) }
        let player = players[c] ?? (try? AVAudioPlayer(data: Synth.wav(c.samples)))
        players[c] = player
        player?.currentTime = 0
        player?.play()
    }

    static func play(_ f: Feel) {
        switch f {
        case .taken: success(); sound(.taken)
        case .skip: tick(); sound(.skip)
        case .snooze: tick(); sound(.snooze)
        case .quiet: tap()
        }
    }
}
