import SwiftUI

enum Mood { case hello, idle, due, nudge, taken, skipped, done, low, adding, sleep, lost }

private struct Spring1 {
    var x: Double
    var v = 0.0

    init(_ x: Double) { self.x = x }

    mutating func step(_ target: Double, _ dt: Double, _ response: Double, _ damping: Double) {
        let k = pow(2 * .pi / response, 2), c = 4 * .pi * damping / response
        v += (k * (target - x) - c * v) * dt
        x += v * dt
    }
}

private struct Pose {
    var w = [12.0, 12.0], h = [26.0, 26.0]
    var curve = 0.0, span = 24.0, stroke = 7.5
    var gx = 0.0, gy = 0.0
    var fast = false, blinks = true
}

final class Rig {
    @MainActor static var relay: Rig?

    var mood: Mood?
    var start = 0.0
    var poked = -1.0
    private var last = 0.0
    private var glance = (0.0, 0.0)
    private var glanceUntil = 0.0
    private var blink = -10.0
    private var nextBlink = 0.0
    private var gx = Spring1(0), gy = Spring1(0), curve = Spring1(0), span = Spring1(24), stroke = Spring1(7.5)
    private var w = [Spring1(12), Spring1(12)], h = [Spring1(26), Spring1(26)]

    private func pose(_ t: Double) -> Pose {
        var p = Pose(gx: glance.0, gy: glance.1)
        func eyes(_ w: Double, _ h: Double, _ x: Double, _ y: Double) { (p.w, p.h, p.gx, p.gy) = ([w, w], [h, h], x, y) }
        func smile(_ k: Double, _ span: Double, _ s: Double, _ y: Double) { (p.curve, p.span, p.stroke, p.gx, p.gy, p.blinks) = (k, span, s, 0, y, false) }
        switch mood ?? .idle {
        case .idle: break
        case .due: eyes(14, 30, -5, 7)
        case .nudge: eyes(15, 29, 0, 1)
        case .hello, .taken: smile(1, 19, 7.5, -2)
        case .done: smile(0.8, 23, 7, -1)
        case .sleep: smile(-1, 22, 5.5, 9)
        case .skipped: eyes(12, 17, 6, 9)
        case .adding: eyes(14, 30, 6, -4)
        case .low:
            eyes(13, 15, [-7.0, 0, 7, 0][Int(t / 0.52) % 4], 10)
            p.fast = true
        case .lost:
            (p.w, p.h, p.gx, p.gy, p.fast) = ([16, 11], [32, 18], [-10.0, 10, -4, 8][Int(t / 0.9) % 4], -3, true)
        }
        if t < poked { (p.w, p.h, p.curve) = ([22, 22], [24, 24], 0) }
        return p
    }

    func copy(_ r: Rig) {
        (mood, start, poked, last, glance, glanceUntil, blink, nextBlink) = (r.mood, r.start, r.poked, r.last, r.glance, r.glanceUntil, r.blink, r.nextBlink)
        (gx, gy, curve, span, stroke, w, h) = (r.gx, r.gy, r.curve, r.span, r.stroke, r.w, r.h)
    }

    func set(_ m: Mood, _ t: Double) {
        guard m != mood else { return }
        let first = mood == nil
        (mood, start) = (m, t)
        if first {
            settle(t)
            nextBlink = t + .random(in: 0.6...3)
            glanceUntil = t + 1
        }
    }

    func settle(_ t: Double) {
        let p = pose(t)
        (gx, gy, curve, span, stroke) = (Spring1(p.gx), Spring1(p.gy), Spring1(p.curve), Spring1(p.span), Spring1(p.stroke))
        w = p.w.map(Spring1.init)
        h = p.h.map(Spring1.init)
        last = t
    }

    func step(_ t: Double) {
        let dt = min(max(t - last, 0), 0.05)
        last = t
        if t > nextBlink { (blink, nextBlink) = (t, t + .random(in: 2.4...6)) }
        if t > glanceUntil {
            glance = [(0, 0), (8, -5), (-9, -3), (6, 5), (-4, -7), (10, 0)].randomElement()!
            glanceUntil = t + .random(in: 1.6...4.2)
        }
        let p = pose(t)
        if !p.blinks { blink = -10 }
        let n = max(1, Int((dt * 120).rounded(.up)))
        for _ in 0..<n {
            let d = dt / Double(n)
            let (r, z) = p.fast ? (0.16, 1.0) : (0.32, 0.82)
            gx.step(p.gx, d, r, z)
            gy.step(p.gy, d, r, z)
            curve.step(p.curve, d, 0.3, 0.8)
            span.step(p.span, d, 0.3, 0.9)
            stroke.step(p.stroke, d, 0.3, 0.9)
            for i in 0...1 {
                w[i].step(p.w[i], d, 0.3, 0.7)
                h[i].step(p.h[i], d, 0.3, 0.7)
            }
        }
    }

    func eyes(_ ctx: inout GraphicsContext, _ t: Double, _ color: Color) {
        let nx = min(max(gx.x / 13, -1), 1)
        let since = t - blink
        let q = since < 0 || since > 0.19 ? 0 : since < 0.07 ? since / 0.07 : 1 - (since - 0.07) / 0.12
        let shut = q * q * (3 - 2 * q)
        let k = min(max(curve.x, -1), 1), m = abs(k), s = k < 0 ? -1.0 : 1.0
        for i in 0...1 {
            let side = i == 1 ? 1.0 : -1.0
            let far = nx * side > 0
            let a = abs(nx) * (1 - m)
            let l = max(0.01, h[i].x - w[i].x)
            let line = [(0.0, -l / 2), (0.0, 0.0), (0.0, l / 2)]
            let arc = [(-span.x / 2, s * span.x * 0.2), (0.0, -s * span.x * 0.6), (span.x / 2, s * span.x * 0.2)]
            let pts = zip(line, arc).map { CGPoint(x: $0.0 + ($1.0 - $0.0) * m, y: $0.1 + ($1.1 - $0.1) * m) }
            var c = ctx
            c.translateBy(x: 100 + side * 15 * (1 - 0.14 * a) * (1 + 0.12 * m) + gx.x, y: 70 + (i == 1 ? 2 : 0) * (1 - m) + gy.x)
            c.rotate(by: .degrees(nx * 18 * (1 - m)))
            c.scaleBy(x: far ? 1 - 0.2 * a : 1 + 0.06 * a, y: max(0.001, (1 - 0.9 * shut) * (far ? 1 - 0.08 * a : 1)))
            c.stroke(Path { $0.move(to: pts[0]); $0.addQuadCurve(to: pts[2], control: pts[1]) }, with: .color(color),
                     style: StrokeStyle(lineWidth: w[i].x + (stroke.x - w[i].x) * m, lineCap: .round))
        }
    }
}

private struct Key {
    var at: Double
    var y = 0.0, sx = 1.0, sy = 1.0, turn = 0.0
}

private struct Dance {
    var time: Double
    var soft: Bool
    var once = false
    var keys: [Key]

    func at(_ t: Double) -> Key {
        let p = once && t >= time ? 1 : (t / time).truncatingRemainder(dividingBy: 1)
        let i = min(keys.lastIndex { $0.at <= p } ?? 0, keys.count - 2)
        let (a, b) = (keys[i], keys[i + 1])
        let curve = soft ? UnitCurve.bezier(startControlPoint: .init(x: 0.4, y: 0), endControlPoint: .init(x: 0.2, y: 1)) : Style.easeOut
        let f = curve.value(at: (p - a.at) / (b.at - a.at))
        func mix(_ x: Double, _ y: Double) -> Double { x + (y - x) * f }
        return Key(at: p, y: mix(a.y, b.y), sx: mix(a.sx, b.sx), sy: mix(a.sy, b.sy), turn: mix(a.turn, b.turn))
    }

    init?(_ m: Mood) {
        switch m {
        case .idle, .done, .adding: self.init(3.6, true, [Key(at: 0), Key(at: 0.5, sx: 1.02, sy: 0.98), Key(at: 1)])
        case .due: self.init(1.3, false, [Key(at: 0), Key(at: 0.3, y: -6, sx: 0.98, sy: 1.03), Key(at: 0.55, sx: 1.03, sy: 0.97), Key(at: 1)])
        case .nudge: self.init(2.4, false, [Key(at: 0), Key(at: 0.08, y: -8, sx: 0.97, sy: 1.04), Key(at: 0.16, sx: 1.04, sy: 0.96), Key(at: 0.24, y: -5), Key(at: 0.32, sx: 1.02, sy: 0.98), Key(at: 0.6), Key(at: 1)])
        case .hello, .taken: self.init(1.3, false, [Key(at: 0), Key(at: 0.12, sx: 1.1, sy: 0.88), Key(at: 0.3, y: -22, sx: 0.92, sy: 1.08), Key(at: 0.48, sx: 1.08, sy: 0.92), Key(at: 0.6, sx: 0.98, sy: 1.02), Key(at: 0.7), Key(at: 1)], once: m == .taken)
        case .skipped: self.init(2.8, true, [Key(at: 0), Key(at: 0.4, y: 4, sx: 1.02, sy: 0.97), Key(at: 1)])
        case .sleep: self.init(5, true, [Key(at: 0, sx: 1.03, sy: 0.94), Key(at: 0.5, sx: 1.045, sy: 0.925), Key(at: 1, sx: 1.03, sy: 0.94)])
        case .lost: self.init(1.8, true, [Key(at: 0), Key(at: 0.25, turn: -4), Key(at: 0.75, turn: 4), Key(at: 1)])
        case .low: return nil
        }
    }

    private init(_ time: Double, _ soft: Bool, _ keys: [Key], once: Bool = false) { (self.time, self.soft, self.keys, self.once) = (time, soft, keys, once) }
}

struct Pip: View {
    private static let room = 1.6

    var mood: Mood
    var size: CGFloat = 88
    var poke = false
    var label: String?
    @State private var rig = Rig()
    @State private var still = 0
    @Environment(\.palette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(_ mood: Mood, size: CGFloat = 88, poke: Bool = false, label: String? = nil) {
        (self.mood, self.size, self.poke, self.label) = (mood, size, poke, label)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: reduced || mood == .low)) { time in
            let t = time.date.timeIntervalSinceReferenceDate
            Canvas { ctx, _ in draw(&ctx, t) }
                .id(still)
        }
        .frame(width: size * Self.room, height: size * Self.room)
        .allowsHitTesting(false)
        .frame(width: size, height: size)
        .contentShape(.rect)
        .gesture(poke ? TapGesture().onEnded(react) : nil)
        .accessibilityHidden(label == nil)
        .accessibilityLabel(label ?? "")
    }

    private func react() {
        rig.poked = Date.now.timeIntervalSinceReferenceDate + 0.6
        Feels.tap()
        guard reduced else { return }
        still += 1
        Task {
            try? await Task.sleep(for: .seconds(0.65))
            still += 1
        }
    }

    private func draw(_ ctx: inout GraphicsContext, _ t: Double) {
        if poke, let r = Rig.relay {
            rig.copy(r)
            Rig.relay = nil
        }
        rig.set(mood, t)
        if reduced || mood == .low { rig.settle(Date.now.timeIntervalSinceReferenceDate) } else { rig.step(t) }
        let gap = size * (Self.room - 1) / 2
        ctx.translateBy(x: gap, y: gap)
        ctx.scaleBy(x: size / 200, y: size / 200)
        extras(&ctx, t)
        if !reduced, let k = Dance(mood)?.at(t - rig.start) {
            ctx.translateBy(x: 100, y: 186 + k.y)
            ctx.rotate(by: .degrees(k.turn))
            ctx.scaleBy(x: k.sx, y: k.sy)
            ctx.translateBy(x: -100, y: -186)
        }
        drawPip(&ctx, p) { rig.eyes(&$0, t, p.eye) }
    }

    private func extras(_ ctx: inout GraphicsContext, _ t: Double) {
        if mood == .adding {
            for (x, y, r, off) in [(164.0, 56.0, 8.0, 0.0), (182, 40, 5.5, 1)] {
                let pulse = reduced ? 0.5 : 0.5 - 0.25 * cos((t + off) / 1.2 * 2 * .pi)
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(p.pip.opacity(pulse)))
            }
        }
        if mood == .sleep {
            for (i, (x, y, size)) in [(150.0, 44.0, 22.0), (166, 28, 15)].enumerated() {
                let q = reduced ? 0.4 : ((t + Double(i) * 1.4) / 3).truncatingRemainder(dividingBy: 1)
                var c = ctx
                c.opacity = q < 0.4 ? q / 0.4 * 0.9 : 0.9 * (1 - (q - 0.4) / 0.6)
                c.draw(Text("z").font(.custom("Gabarito", fixedSize: size).weight(.heavy)).foregroundStyle(p.star), at: CGPoint(x: x + 10 * q, y: y - 20 * q))
            }
        }
    }
}
