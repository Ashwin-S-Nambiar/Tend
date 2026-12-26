import SwiftUI

func drawPip(_ ctx: inout GraphicsContext, _ p: Palette, eyes: (inout GraphicsContext) -> Void) {
    ctx.translateBy(x: 100, y: 104)
    ctx.rotate(by: .degrees(-14))
    ctx.translateBy(x: -100, y: -104)
    let capsule = Path(roundedRect: CGRect(x: 64, y: 22, width: 72, height: 164), cornerRadius: 36, style: .circular)
    ctx.fill(capsule, with: .color(p.pip))
    var belly = ctx
    belly.clip(to: Path(CGRect(x: 0, y: 116, width: 200, height: 84)))
    belly.fill(capsule, with: .color(p.pipDeep.opacity(0.9)))
    eyes(&ctx)
}

struct StillPip: View {
    var size: CGFloat
    var asleep = false
    @Environment(\.palette) private var p

    var body: some View {
        Canvas { ctx, s in
            ctx.scaleBy(x: s.width / 200, y: s.width / 200)
            drawPip(&ctx, p) { c in
                for (x, y) in [(85.0, 70.0), (115.0, 72.0)] {
                    if asleep {
                        c.stroke(Path { b in
                            b.move(to: CGPoint(x: x - 11, y: y + 5))
                            b.addQuadCurve(to: CGPoint(x: x + 11, y: y + 5), control: CGPoint(x: x, y: y + 22))
                        }, with: .color(p.eye), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                    } else {
                        c.fill(Path(roundedRect: CGRect(x: x - 6, y: y - 13, width: 12, height: 26), cornerRadius: 6), with: .color(p.eye))
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
