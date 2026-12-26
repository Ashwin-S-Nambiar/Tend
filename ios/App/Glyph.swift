import SwiftUI

struct Glyph: View {
    var icon: ImageResource
    var size: CGFloat

    init(_ icon: ImageResource, size: CGFloat = 22) { (self.icon, self.size) = (icon, size) }

    var body: some View {
        Image(icon).renderingMode(.template).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
    }
}

struct CheckMark: Shape {
    func path(in r: CGRect) -> Path {
        Path { b in
            b.move(to: CGPoint(x: 6.6, y: 12.7))
            b.addCurve(to: CGPoint(x: 10.3, y: 16.4), control1: CGPoint(x: 8.2, y: 13.6), control2: CGPoint(x: 9.4, y: 14.8))
            b.addCurve(to: CGPoint(x: 17.6, y: 7.9), control1: CGPoint(x: 12, y: 13), control2: CGPoint(x: 14.3, y: 10.1))
        }
        .applying(CGAffineTransform(scaleX: r.width / 24, y: r.height / 24))
    }
}

private struct Dash: Shape {
    func path(in r: CGRect) -> Path {
        Path { b in
            b.move(to: CGPoint(x: r.width * 0.33, y: r.midY))
            b.addLine(to: CGPoint(x: r.width * 0.67, y: r.midY))
        }
    }
}

private struct Coat: Shape {
    func path(in r: CGRect) -> Path {
        let tilt = r.width * 0.12
        return Path { b in
            b.move(to: CGPoint(x: 0, y: r.midY + tilt))
            b.addLine(to: CGPoint(x: r.maxX, y: r.midY - tilt))
            b.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            b.addLine(to: CGPoint(x: 0, y: r.maxY))
            b.closeSubpath()
        }
    }
}

struct Tick: View {
    var on = true
    var size: CGFloat = 28
    var skipped = false
    @State private var drawn: CGFloat = 0
    @Environment(\.palette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack {
            Circle().strokeBorder(p.lineStrong, lineWidth: 2).opacity(on ? 0 : 1)
            Group {
                Circle().fill(skipped ? p.line : p.pip)
                if !skipped { Coat().fill(p.pipDeep.opacity(p.isDark ? 0 : 0.9)).clipShape(.circle) }
            }
            .scaleEffect(on ? 1 : 0.4).opacity(on ? 1 : 0)
            let ink = StrokeStyle(lineWidth: size * 0.125, lineCap: .round, lineJoin: .round)
            if skipped {
                Dash().trim(from: 0, to: drawn).stroke(p.soft, style: ink)
            } else {
                CheckMark().trim(from: 0, to: drawn).stroke(p.onPip, style: ink).opacity(on ? 1 : 0)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear { draw(on, 0.06) }
        .onChange(of: on) { draw(on, 0) }
        .animation(reduced ? .easeOut(duration: 0.15) : .spring(duration: 0.34, bounce: 0.25), value: on)
    }

    private func draw(_ on: Bool, _ wait: Double) {
        guard on, !reduced else { return drawn = on ? 1 : 0 }
        withAnimation(.timingCurve(0.3, 0.7, 0.2, 1, duration: 0.32).delay(wait)) { drawn = 1 }
    }
}

struct ButtonTick: View {
    @Environment(\.palette) private var p
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        ZStack {
            Circle().fill(p.onPip)
            CheckMark().stroke(p.pipDeep, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 23, height: 23).opacity(enabled ? 1 : 0.6).accessibilityHidden(true)
    }
}

struct Tile: View {
    var title: String
    var icon: ImageResource
    var action: () -> Void
    @Environment(\.palette) private var p
    @Environment(\.isEnabled) private var enabled

    init(_ title: String, _ icon: ImageResource, action: @escaping () -> Void) { (self.title, self.icon, self.action) = (title, icon, action) }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Glyph(icon, size: 24).foregroundStyle(p.pipInk)
                Text(title).font(.display(14, .semibold)).foregroundStyle(p.ink).oneLine()
            }
            .frame(maxWidth: .infinity, minHeight: 62)
            .contentShape(.rect(cornerRadius: 24))
            .opacity(enabled ? 1 : 0.45)
            .glassEffect(.regular.interactive(enabled), in: .rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
    }
}
