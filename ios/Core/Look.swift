import SwiftUI

extension Color {
    init(_ hex: UInt32, _ alpha: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: alpha)
    }

    init(css: String) {
        let s = css.hasPrefix("#") ? String(css.dropFirst()) : css
        self.init(UInt32(s.count == 3 ? s.map { "\($0)\($0)" }.joined() : s, radix: 16) ?? 0xFFFFFF)
    }
}

struct Palette {
    var milk = Color(0xFAF7F3), card = Color(0xFFFFFF), ink = Color(0x1D2430), soft = Color(0x5E6673)
    var line = Color(0x1D2430, 0.1), lineStrong = Color(0x1D2430, 0.18)
    var pip = Color(0x17A58F), pipDeep = Color(0x0E8576), pipInk = Color(0x0B7568), onPip = Color(0xFFFFFF), pipWash = Color(0xDDF3EE)
    var sun = Color(0xFFC845), sunWash = Color(0xFFF1C9), noon = Color(0xFF8B5E), noonWash = Color(0xFFE4D8)
    var dusk = Color(0x7CC4F0), duskWash = Color(0xDFF1FC), night = Color(0x182544), night2 = Color(0x22335C), star = Color(0xFFE38A)
    var eye = Color(0xFFFFFF), danger = Color(0xB4402F)
    var isDark = false

    static let light = Palette()
    static let dark = Palette(
        milk: Color(0x0E1528), card: Color(0x172340), ink: Color(0xF2EEE8), soft: Color(0xA9B2C3),
        line: Color(0xF2EEE8, 0.12), lineStrong: Color(0xF2EEE8, 0.22),
        pip: Color(0x2CC1AA), pipDeep: Color(0x2CC1AA), pipInk: Color(0x5ED6C3), onPip: Color(0x0B1A2E), pipWash: Color(0x12343A),
        sunWash: Color(0x3A3320), noonWash: Color(0x3B2627), duskWash: Color(0x1A3350),
        eye: Color(0x0B1A2E), danger: Color(0xFF9A8A), isDark: true
    )

    static func pip(_ f: Double) -> Palette {
        var p = light
        p.pip = light.pip.mix(with: dark.pip, by: f)
        p.pipDeep = light.pipDeep.mix(with: dark.pipDeep, by: f)
        p.eye = light.eye.mix(with: dark.eye, by: f)
        return p
    }

    func wash(_ s: DayScene) -> Color {
        switch s {
        case .morning: sunWash
        case .afternoon: noonWash
        case .evening: duskWash
        case .night: night
        }
    }

    func orb(_ s: DayScene) -> Color {
        switch s {
        case .morning: sun
        case .afternoon: noon
        case .evening: dusk
        case .night: star
        }
    }

    func hill(_ s: DayScene) -> Color {
        switch s {
        case .morning: sun.opacity(0.38)
        case .afternoon: noon.opacity(0.26)
        case .evening: dusk.opacity(0.34)
        case .night: night2
        }
    }

    func tile(_ s: DayScene) -> Color { s == .night ? (isDark ? night2 : night) : wash(s) }
}

extension EnvironmentValues {
    @Entry var palette = Palette.light
}

extension Font {
    static func display(_ size: CGFloat, _ weight: Font.Weight = .heavy, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Gabarito", size: size, relativeTo: style).weight(weight)
    }

    static func ui(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Rethink Sans", size: size, relativeTo: style).weight(weight)
    }
}

extension View {
    func oneLine(_ scale: CGFloat = 0.75) -> some View { lineLimit(1).minimumScaleFactor(scale).fixedSize(horizontal: false, vertical: true).dynamicTypeSize(...DynamicTypeSize.xxLarge) }

    func noteLines() -> some View { lineLimit(nil).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).dynamicTypeSize(...DynamicTypeSize.xxLarge) }
}

func sceneOrb(_ size: CGSize, _ scene: DayScene) -> (center: CGPoint, radius: CGFloat) {
    let (w, h) = (size.width, size.height), side = min(w, h)
    func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(max(v, lo), hi) }
    if scene == .night {
        let r = clamp(side * 0.16, 34, 110) / 2
        return (h > 480 ? CGPoint(x: w * 0.24, y: h * 0.18) : CGPoint(x: w - clamp(w * 0.14, 20, 180) - r, y: clamp(h * 0.08, 14, 90) + r), r)
    }
    let r = clamp(side * 0.3, 56, 190) / 2
    return (CGPoint(x: w - clamp(w * 0.04, -20, 120) - r, y: scene == .evening ? h * 0.76 : clamp(-h * 0.04, -24, 40) + r), r)
}

func drawScene(_ ctx: inout GraphicsContext, _ size: CGSize, _ scene: DayScene, _ p: Palette, drift: Double = 0, wash: Color? = nil, rise: Double = 1) {
    let (w, h) = (size.width, size.height)
    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(wash ?? p.wash(scene)))
    if scene == .night {
        let stars: [(Double, Double, Double)] = [(8, 22, 1.2), (22, 58, 0.9), (34, 14, 1), (47, 40, 0.8), (58, 70, 1.1), (66, 18, 0.9), (79, 52, 1.2), (91, 30, 0.8), (14, 82, 0.8), (72, 86, 0.9)]
        for copy in 0...1 {
            for (x, y, r) in stars {
                let cx = (Double(copy) - drift + x / 100) * w
                ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: y / 100 * h * 0.42 - r, width: r * 2, height: r * 2)), with: .color(p.star))
            }
        }
    }
    let orb = sceneOrb(size, scene)
    let c = CGPoint(x: orb.center.x, y: orb.center.y + (1 - rise) * h * 0.5)
    ctx.fill(scene == .night ? moon(c, orb.radius) : Path(ellipseIn: CGRect(x: c.x - orb.radius, y: c.y - orb.radius, width: orb.radius * 2, height: orb.radius * 2)), with: .color(p.orb(scene)))
    let hh = h * 0.34, y0 = h - hh, sx = w / 300, sy = hh / 80
    ctx.fill(Path { b in
        b.move(to: CGPoint(x: 0, y: y0 + 46 * sy))
        b.addQuadCurve(to: CGPoint(x: 160 * sx, y: y0 + 40 * sy), control: CGPoint(x: 80 * sx, y: y0 + 6 * sy))
        b.addQuadCurve(to: CGPoint(x: w, y: y0 + 30 * sy), control: CGPoint(x: 240 * sx, y: y0 + 74 * sy))
        b.addLine(to: CGPoint(x: w, y: h))
        b.addLine(to: CGPoint(x: 0, y: h))
        b.closeSubpath()
    }, with: .color(p.hill(scene)))
}

func moon(_ c: CGPoint, _ r: CGFloat) -> Path {
    func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
    return disc(c.x, c.y, r).subtracting(disc(c.x - r * 0.6, c.y - r * 0.24, r * 0.92))
}

struct SceneArt: View {
    var scene: DayScene
    @Environment(\.palette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        if scene == .night, !reduced {
            TimelineView(.animation(minimumInterval: 1 / 20)) { t in
                Canvas { drawScene(&$0, $1, scene, p, drift: t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 120) / 120) }
            }
        } else {
            Canvas { drawScene(&$0, $1, scene, p) }
        }
    }
}

func drawSceneIcon(_ ctx: inout GraphicsContext, _ scene: DayScene, _ p: Palette) {
    func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
    switch scene {
    case .morning:
        ctx.fill(disc(13, 15, 7), with: .color(p.sun))
        ctx.stroke(Path { b in
            b.move(to: CGPoint(x: 3, y: 21))
            b.addQuadCurve(to: CGPoint(x: 23, y: 21), control: CGPoint(x: 13, y: 15))
        }, with: .color(p.sun), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    case .afternoon: ctx.fill(disc(13, 13, 9), with: .color(p.noon))
    case .evening:
        var c = ctx
        c.clip(to: Path(CGRect(x: 0, y: 0, width: 26, height: 18)))
        c.fill(disc(13, 18, 10), with: .color(p.dusk))
    case .night: ctx.fill(disc(12, 14, 9).subtracting(disc(18, 9, 8)), with: .color(p.star))
    }
}

struct SceneIcon: View {
    var scene: DayScene
    var size: CGFloat = 26
    @Environment(\.palette) private var p

    var body: some View {
        Canvas { ctx, s in
            ctx.scaleBy(x: s.width / 26, y: s.width / 26)
            drawSceneIcon(&ctx, scene, p)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct Ring: View {
    var day: WeekDay
    var stroke: CGFloat = 4.5
    @Environment(\.palette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack {
            Circle().strokeBorder(
                day.today ? p.ink.opacity(day.fill < 1 ? 0.35 : 1) : p.line,
                style: StrokeStyle(lineWidth: stroke, dash: day.future ? [2, 4] : [])
            )
            Circle().inset(by: stroke / 2).trim(from: 0, to: day.fill)
                .stroke(p.pip, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduced ? nil : .smooth(duration: 0.6), value: day.fill)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
