import SwiftUI

let pillColors: [(css: String, name: String)] = [
    ("#ffffff", "White"), ("#f6d57a", "Cream yellow"), ("#e9a23b", "Amber"), ("#f2c230", "Yellow"), ("#f08a6c", "Coral"), ("#b3263a", "Red"),
    ("#f4b6c2", "Pink"), ("#8fc6e8", "Light blue"), ("#3c6fb6", "Blue"), ("#9bd3a6", "Green"), ("#6b4a3a", "Brown"), ("#2a2f3a", "Black"),
]

struct Pill: View {
    var look: Look
    var form: MedForm
    var size: CGFloat = 24

    var body: some View {
        Canvas { ctx, s in
            if form == .tablet || form == .capsule { tablet(&ctx, s.width) } else {
                ctx.scaleBy(x: s.width / 32, y: s.width / 32)
                container(&ctx, look.colors.first ?? "#8fc6e8")
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func tablet(_ ctx: inout GraphicsContext, _ w: CGFloat) {
        let a = look.colors.first ?? "#ffffff"
        let b = look.colors.count > 1 ? look.colors[1] : nil
        let shape = form == .capsule ? .cap : look.shape
        let (pw, ph) = shape == .round ? (w * 0.75, w * 0.75) : (w, w * (shape == .cap ? 0.46 : 0.56))
        let r = CGRect(x: (w - pw) / 2, y: (w - ph) / 2, width: pw, height: ph)
        let path = shape == .oval ? Path(ellipseIn: r) : Path(roundedRect: r, cornerRadius: ph / 2, style: .circular)
        ctx.translateBy(x: w / 2, y: w / 2)
        ctx.rotate(by: .degrees(-32))
        ctx.translateBy(x: -w / 2, y: -w / 2)
        ctx.fill(path, with: .color(Color(css: a)))
        if let b {
            var half = ctx
            half.clip(to: Path(CGRect(x: w / 2, y: 0, width: w, height: w)))
            half.fill(path, with: .color(Color(css: b)))
        }
        if a == "#ffffff" || b == "#ffffff" { ctx.stroke(path, with: .color(Color(0x1D2430, 0.18)), lineWidth: 1.5) }
    }

    private func container(_ ctx: inout GraphicsContext, _ css: String) {
        let part = GraphicsContext.Shading.color(Color(0xCFC8BD)), fill = GraphicsContext.Shading.color(Color(css: css))
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
            Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .circular)
        }
        func turn(_ a: Double) {
            ctx.translateBy(x: 16, y: 16)
            ctx.rotate(by: .degrees(a))
            ctx.translateBy(x: -16, y: -16)
        }
        func body(_ path: Path) {
            ctx.fill(path, with: fill)
            if css == "#ffffff" { ctx.stroke(path, with: .color(Color(0x1D2430, 0.18)), lineWidth: 1.2) }
        }
        func glass(_ path: Path, _ o: Double) { ctx.fill(path, with: .color(.white.opacity(o))) }
        func taper(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> Path { Path { $0.addLines([a, b, c, d]); $0.closeSubpath() } }
        switch form {
        case .liquid:
            ctx.fill(box(12, 2.5, 8, 5, 1.5), with: part)
            ctx.fill(box(13, 7, 6, 3.5, 0), with: part)
            body(box(8, 10, 16, 19.5, 4))
            glass(box(8.6, 16, 14.8, 7, 0), 0.8)
        case .drops:
            ctx.fill(taper(CGPoint(x: 14.2, y: 2.5), CGPoint(x: 17.8, y: 2.5), CGPoint(x: 19, y: 9), CGPoint(x: 13, y: 9)), with: part)
            ctx.fill(box(11, 9, 10, 4, 1.2), with: part)
            body(box(9, 13, 14, 16.5, 4))
            glass(box(9.6, 18, 12.8, 5.5, 0), 0.8)
        case .puff:
            ctx.fill(box(11, 2.5, 8, 10.5, 2.5), with: part)
            ctx.fill(box(8.5, 11, 13, 18.5, 3.5), with: fill)
            ctx.fill(box(17, 22, 10.5, 7.5, 2.5), with: fill)
        case .injection:
            turn(32)
            ctx.fill(box(12.5, 2, 7, 21, 3.2), with: fill)
            glass(box(14.2, 7.5, 3.6, 7, 1.2), 0.85)
            ctx.fill(box(13.5, 23, 5, 3.5, 1), with: part)
            ctx.fill(box(15.3, 26.5, 1.4, 4, 0), with: .color(Color(0x9AA0A8)))
        case .patch:
            turn(-12)
            ctx.fill(box(4.5, 4.5, 23, 23, 6.5), with: fill)
            glass(box(10, 10, 12, 12, 3.2), 0.65)
        case .cream:
            turn(-24)
            ctx.fill(box(9, 2.5, 14, 3.5, 1), with: part)
            body(taper(CGPoint(x: 9.5, y: 6), CGPoint(x: 22.5, y: 6), CGPoint(x: 19.9, y: 23.5), CGPoint(x: 12.1, y: 23.5)))
            ctx.fill(box(12, 23.5, 8, 6, 1.8), with: part)
        case .tablet, .capsule: break
        }
    }
}

struct PillChip: View {
    var med: (look: Look, form: MedForm)
    var size: CGFloat = 40
    var tile: Color?
    @Environment(\.palette) private var p

    init(_ m: Medicine, size: CGFloat = 40, tile: Color? = nil) {
        med = (m.look, m.form)
        self.size = size
        self.tile = tile
    }

    var body: some View {
        Pill(look: med.look, form: med.form, size: size * 0.6)
            .frame(width: size, height: size)
            .background(tile ?? p.milk, in: .rect(cornerRadius: size * 0.325))
    }
}
