import SwiftUI

@MainActor
private final class Beat: NSObject {
    private var step: (Double) -> Bool
    private var last = 0.0

    @discardableResult
    init(_ step: @escaping (Double) -> Bool) {
        self.step = step
        super.init()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        let gap = last == 0 ? 0 : now - last
        last = now
        if !step(gap) { link.invalidate() }
    }

    static func calm() async {
        await withCheckedContinuation { c in
            var still = 0, spent = 0.0
            Beat { gap in
                spent += gap
                still = gap > 0 && gap < 0.03 ? still + 1 : 0
                guard still >= 3 || spent > 0.7 else { return true }
                c.resume()
                return false
            }
        }
    }
}

private let day: [DayScene] = [.morning, .afternoon, .evening, .night]
private let tower: [(y: CGFloat, scale: CGFloat)] = [(-29, 3.1), (-79, 2.7), (-117, 2.5), (-145, 1.9)]
private let pipHeld = (y: CGFloat(73), size: CGFloat(196))

private func span(_ t: Double, _ at: Double, _ d: Double) -> Double { min(max((t - at) / d, 0), 1) }
private func bump(_ t: Double, _ at: Double, _ d: Double) -> Double { sin(.pi * span(t, at, d)) }
private func ease(_ x: Double) -> Double { x * x * (3 - 2 * x) }
private func mix(_ a: CGFloat, _ b: CGFloat, _ f: Double) -> CGFloat { a + (b - a) * f }
private func spring(_ t: Double, _ at: Double, _ d: Double, _ bounce: Double = 0) -> Double {
    t <= at ? 0 : Spring(duration: d / 1000, bounce: bounce).value(target: 1.0, time: (t - at) / 1000)
}

@MainActor @Observable
final class Juggler {
    enum Act { case back, first, home }

    private struct Timing {
        var arrive: Double, start: Double, gap: Double, flight: Double, pip: Double, glide: Double
        var lift: [CGFloat]
        var hold = 0.0
    }

    enum Goal { case tile(String), orb, bead, pip }

    private(set) var act: Act
    private(set) var on = true
    private(set) var t = 0.0
    @ObservationIgnored let rig = Rig()
    @ObservationIgnored private var goals: [Goal] = []
    @ObservationIgnored private var down: Set<Int> = []
    @ObservationIgnored private var from = CGRect.zero
    @ObservationIgnored private var size = CGSize.zero
    private let router = Router.shared

    init(first: Bool) { act = first ? .first : .back }

    private var time: Timing {
        switch act {
        case .back: Timing(arrive: 270, start: 150, gap: 48, flight: 400, pip: 330, glide: 540, lift: [70, 96, 120, 150])
        case .first: Timing(arrive: 220, start: 170, gap: 85, flight: 520, pip: 460, glide: 520, lift: [190, 170, 180, 190], hold: 170)
        case .home: Timing(arrive: 430, start: 150, gap: 60, flight: 560, pip: 420, glide: 540, lift: [250, 300, 300, 280])
        }
    }

    private func leaves(_ i: Int) -> Double { time.start + Double(3 - i) * time.gap }
    private func lands(_ i: Int) -> Double { leaves(i) + time.flight + time.hold }
    private var settled: Double { time.pip + time.glide }
    private var end: Double { max(settled, lands(0)) + 40 }

    static func ready() async { await Beat.calm() }

    func skip() {
        if !router.arrived { router.arrived = true }
        if !router.landed { router.landed = true }
        if !router.flying.isEmpty { router.flying = [] }
        on = false
    }

    func play(_ act: Act, in size: CGSize, from: CGRect = .zero, done: @escaping () -> Void = {}) {
        (self.act, self.size, self.from, t, down) = (act, size, from, 0, [])
        goals = day.enumerated().map { i, s in act == .first ? .bead : perch(s) }
        var keys = Set(goals.compactMap { if case .tile(let k) = $0 { k } else { nil } })
        if act != .back { keys.formUnion((0..<4).map(Track.key)) }
        router.flying = keys
        if act == .home { (router.landed, router.arrived) = (false, false) }
        on = true
        Beat { [self] gap in
            t += min(gap, 1 / 30) * 1000
            if t >= time.arrive, !router.arrived { router.arrived = true }
            for i in 0..<4 where t >= lands(i) && !down.contains(i) {
                down.insert(i)
                switch goals[i] {
                case .tile(let k): router.flying.remove(k)
                case .bead: router.flying.remove(Track.key(i))
                default: break
                }
            }
            if t >= settled, !router.landed {
                Rig.relay = rig
                router.landed = true
            }
            guard t >= end else { return true }
            skip()
            done()
            return false
        }
    }

    private func perch(_ s: DayScene) -> Goal {
        let seen = router.perches.filter { $0.value.scene == s && $0.value.rect.midY < size.height - 100 && $0.value.rect.minY > 40 }
        if let k = seen.min(by: { $0.value.rect.minY < $1.value.rect.minY })?.key { return .tile(k) }
        return router.hero?.scene == s ? .orb : .pip
    }

    private func goal(_ i: Int) -> (at: CGPoint, scale: CGFloat, fades: Bool) {
        switch goals[i] {
        case .tile(let k):
            if let r = router.perches[k]?.rect { return (CGPoint(x: r.midX, y: r.midY), 1, false) }
        case .orb:
            if let h = router.hero {
                let o = sceneOrb(h.rect.size, h.scene)
                let (c, r): (CGPoint, CGFloat) = [(CGPoint(x: 13, y: 15), 7), (CGPoint(x: 13, y: 13), 9), (CGPoint(x: 13, y: 18), 10), (CGPoint(x: 12, y: 14), 9)][i]
                let k = o.radius / r
                return (CGPoint(x: h.rect.minX + o.center.x - (c.x - 13) * k, y: h.rect.minY + o.center.y - (c.y - 13) * k), k, true)
            }
        case .bead: return (Track.spot(i, in: router.track), (act == .first && i > 0 ? 17 : 22) / 26, false)
        case .pip: break
        }
        let r = router.stage?.rect ?? CGRect(x: size.width / 2, y: size.height / 2, width: 0, height: 0)
        return (CGPoint(x: r.midX, y: r.midY), 0.6, true)
    }

    private func start(_ i: Int, _ mid: CGPoint) -> (at: CGPoint, scale: CGFloat) {
        if act == .home { return (Track.spot(i, in: router.track), (i == 3 ? 22 : 17) / 26) }
        let held = min(t, leaves(i))
        let sway = sin(held / 95 + Double(i) * 0.8) * (1.5 + Double(i) * 1.3) * span(held, 0, 90)
        return (CGPoint(x: mid.x + sway, y: mid.y + tower[i].y + bump(held, 0, act == .back ? 220 : 240) * CGFloat(16 - i * 2)), tower[i].scale)
    }

    func draw(_ ctx: inout GraphicsContext, _ s: CGSize, ground: Color) {
        if act == .back { ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .color(ground.opacity(1 - span(t, 270, 180)))) }
        let mid = CGPoint(x: s.width / 2, y: s.height / 2)
        if !router.landed || t == 0 { drawPip(&ctx, mid) }
        for i in 0..<4 where !down.contains(i) { drawShape(&ctx, i, mid) }
    }

    private func drawShape(_ ctx: inout GraphicsContext, _ i: Int, _ mid: CGPoint) {
        let u = span(t, leaves(i), time.flight)
        let a = start(i, mid)
        var c = ctx
        guard u > 0, !goals.isEmpty else {
            place(&c, a.at, a.scale, i)
            return
        }
        let z = goal(i)
        let at = CGPoint(x: mix(a.at.x, z.at.x, u + 0.35 * (1 - pow(1 - u, 3) - u)), y: mix(a.at.y, z.at.y, u * u * 0.55 + u * 0.45) - time.lift[i] * 4 * u * (1 - u))
        let after = t - leaves(i) - time.flight
        let jelly = after > 0 ? 0.3 * exp(-after / 90) * sin(after / 36) : 0
        if z.fades { c.opacity = 1 - span(u, 0.72, 0.28) }
        if act == .first, i > 0 { c.opacity = 1 - 0.6 * span(after, 0, time.hold) }
        place(&c, at, mix(a.scale, z.scale, ease(u)), i, turn: sin(.pi * u) * (i % 2 == 0 ? -26 : 26), jelly: jelly, tint: act == .first ? u : 0)
    }

    private func place(_ c: inout GraphicsContext, _ at: CGPoint, _ scale: CGFloat, _ i: Int, turn: Double = 0, jelly: Double = 0, tint: Double = 0) {
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .degrees(turn))
        c.scaleBy(x: scale * (1 + jelly), y: scale * (1 - jelly))
        c.translateBy(x: -13, y: -13)
        var p = Palette.light
        if i == 3, tint > 0 { p.star = p.star.mix(with: Track.star, by: tint) }
        drawSceneIcon(&c, day[i], p)
    }

    private func drawPip(_ ctx: inout GraphicsContext, _ mid: CGPoint) {
        let now = Date.now.timeIntervalSinceReferenceDate
        let home = act == .home
        rig.set(home || t > 240 ? .hello : .idle, now)
        rig.step(now)
        let f = spring(t, time.pip, time.glide, 0.08), arc = sin(.pi * min(max(f, 0), 1))
        let to = router.stage?.rect ?? from
        let a = home ? (at: CGPoint(x: from.midX, y: from.midY), size: from.width) : (at: CGPoint(x: mid.x, y: mid.y + pipHeld.y), size: pipHeld.size)
        let lost = router.stage == nil && !home
        let dip = home ? bump(t, 90, 200) : bump(t, 0, act == .back ? 220 : 240)
        let up = home ? 40 * bump(t, 190, 300) + 30 * arc : act == .back ? 24 * bump(t, 170, 240) + 30 * arc : 26 * bump(t, 190, 260)
        let stretch = home ? 0.08 * bump(t, 200, 180) : 0.07 * bump(t, 180, 200)
        let turn = home ? 0 : 14 * (1 - f)
        let size = lost ? a.size : mix(a.size, to.width, f)
        let x = lost ? a.at.x : mix(a.at.x, to.midX, f), y = lost ? a.at.y : mix(a.at.y, to.midY, f)
        var c = ctx
        if lost { c.opacity = 1 - span(t, time.pip, 200) }
        let k = size / 200
        c.translateBy(x: x - k * 84 * sin(turn * .pi / 180), y: y + 88 * k + (home ? 0 : dip * 4 * (1 - f)) - up)
        c.rotate(by: .degrees(turn))
        c.scaleBy(x: k * (1 + 0.07 * dip), y: k * (1 - 0.1 * dip + stretch))
        c.translateBy(x: -100, y: -188)
        let p = Palette.pip(router.stageDark && act != .first ? min(max(f, 0), 1) : 0)
        let gaze = home ? 0 : act == .back ? -9 * (1 - min(1, spring(t, 150, 520, 0.12))) : -9 * (1 - span(t, 600, 300))
        Tend.drawPip(&c, p) { e in
            e.translateBy(x: 0, y: gaze)
            rig.eyes(&e, now, p.eye)
        }
    }

    var dawn: (box: CGRect, radius: CGFloat, scene: DayScene, light: Double, show: Double, fade: Double)? {
        guard act == .home, on else { return nil }
        let f = spring(t, 330, 560), u = min(max(f, 0), 1)
        let full = CGRect(origin: .zero, size: size)
        guard let h = router.hero else {
            if router.sky { return (full, 0, .night, 0, 0, 1 - span(t, 330, 260)) }
            let r = router.stage?.rect ?? from
            return (blend(full, r.insetBy(dx: r.width * 0.42, dy: r.height * 0.42), u), size.width * 0.5 * min(1, u * 1.6), .morning, u, max(0.01, span(t, 250, 150)), 1 - span(u, 0.8, 0.2))
        }
        return (blend(full, h.rect, f), 30 * min(1, u * 1.6), h.scene, min(1, u * 1.15), max(0.01, span(t, 250, 150)), 1 - span(t, 640, 180))
    }

    private func blend(_ a: CGRect, _ b: CGRect, _ f: Double) -> CGRect {
        CGRect(x: mix(a.minX, b.minX, f), y: mix(a.minY, b.minY, f), width: max(0, mix(a.width, b.width, f)), height: max(0, mix(a.height, b.height, f)))
    }
}

struct Juggle: View {
    var juggler: Juggler

    static let ground = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.traitCollection.userInterfaceStyle == .dark ? Palette.dark.milk : Palette.light.milk

    var body: some View {
        let t = juggler.t
        Canvas { ctx, s in if t >= 0 { juggler.draw(&ctx, s, ground: Self.ground) } }
            .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct Window: Shape {
    var rect: CGRect
    var radius: CGFloat

    func path(in _: CGRect) -> Path { Path(roundedRect: rect, cornerRadius: min(radius, rect.width / 2, rect.height / 2)) }
}

struct Daybreak: ViewModifier {
    var juggler: Juggler
    @Environment(\.colorScheme) private var scheme

    private static let ramp: [(at: Double, color: Color)] = [(0, Color(0x182544)), (0.3, Color(0x3D4A78)), (0.55, Color(0xF0A98A)), (0.78, Color(0xFFD98F))]

    func body(content: Content) -> some View {
        if let d = juggler.dawn {
            let p = Router.shared.stageDark ? Palette.dark : .light
            content.opacity(d.show < 1 ? 1 : 0).overlay {
                Canvas { ctx, _ in
                    ctx.translateBy(x: d.box.minX, y: d.box.minY)
                    ctx.opacity = d.show
                    drawScene(&ctx, d.box.size, d.scene, p, wash: wash(d.light, d.scene, p), rise: d.light)
                }
            }
            .clipShape(Window(rect: d.box, radius: d.radius)).opacity(d.fade)
        } else {
            content
        }
    }

    private func wash(_ f: Double, _ s: DayScene, _ p: Palette) -> Color {
        let goal = p.wash(s)
        if p.isDark || s == .night || s == .evening { return Palette.light.night.mix(with: goal, by: f) }
        let stops = Self.ramp + [(at: 1, color: goal)]
        let i = min(stops.lastIndex { $0.at <= f } ?? 0, stops.count - 2)
        let (a, b) = (stops[i], stops[i + 1])
        return a.color.mix(with: b.color, by: (f - a.at) / (b.at - a.at))
    }
}

struct Arrive: ViewModifier {
    @State private var router = Router.shared
    @State private var spot = Spot()
    @Environment(\.accessibilityReduceMotion) private var reduced

    private final class Spot { var y = 0.0 }

    func body(content: Content) -> some View {
        let up = router.arrived
        content.opacity(up ? 1 : 0).offset(y: up || reduced ? 0 : 24)
            .animation(up ? .spring(duration: 0.42, bounce: 0).delay(min(max(spot.y - 100, 0) / 5000, 0.16)) : nil, value: up)
            .onGeometryChange(for: Double.self) { $0.frame(in: .global).minY } action: { spot.y = $0 }
    }
}

struct SceneTile: View {
    var slot: Slot
    @State private var router = Router.shared
    @State private var squash: CGFloat = 0
    @Environment(\.palette) private var p

    var body: some View {
        let out = router.flying.contains(slot.key)
        SceneIcon(scene: slot.scene).opacity(out ? 0 : 1).frame(width: 46, height: 46).background(p.tile(slot.scene), in: .rect(cornerRadius: 15))
            .scaleEffect(x: 1 + squash, y: 1 - squash)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { router.perches[slot.key] = ($0, slot.scene) }
            .onDisappear { router.perches[slot.key] = nil }
            .onChange(of: out) {
                guard !out else { return }
                withAnimation(.easeOut(duration: 0.06)) { squash = 0.14 } completion: {
                    withAnimation(.spring(duration: 0.34, bounce: 0.5)) { squash = 0 }
                }
            }
    }
}
