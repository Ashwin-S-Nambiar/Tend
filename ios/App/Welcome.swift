import SwiftUI

private let skies = [0xFFC845, 0xFFC98A, 0xFFCDB6, 0xE6D0EE, 0xC3E4F9, 0x5C7FB8, 0x182544].map { Color(UInt32($0)) }
private let hills = [0xF2B22E, 0xFBAE62, 0xFFAF8D, 0xCDB0E0, 0x9DD2F4, 0x3F5E9C, 0x22335C].map { Color(UInt32($0)) }
private let orbs = [0xFFE9A6, 0xFFB56E, 0xFF8B5E, 0xC99BE0, 0x7CC4F0, 0x6FA6DE, 0x6FA6DE].map { Color(UInt32($0)) }

private func blend(_ list: [Color], _ pos: Double) -> Color {
    let x = min(max(pos * 2, 0), Double(list.count - 1))
    let i = min(Int(x), list.count - 2)
    return list[i].mix(with: list[i + 1], by: x - Double(i), in: .device)
}

private struct Sky: View, Animatable {
    var pos: Double
    var ground: CGFloat
    var reach: CGFloat

    var animatableData: AnimatablePair<Double, CGFloat> {
        get { AnimatablePair(pos, ground) }
        set { (pos, ground) = (newValue.first, newValue.second) }
    }

    var body: some View {
        Canvas { ctx, s in
            let at = min(max(pos, 0), 3), w = s.width, reach = min(reach, w)
            ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .color(blend(skies, at)))
            let night = min(max(at - 2, 0), 1)
            func disc(_ c: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) }
            for (x, y, r) in [(0.08, 0.2, 1.6), (0.2, 0.5, 1.1), (0.33, 0.12, 1.3), (0.47, 0.34, 1), (0.6, 0.08, 1.4), (0.68, 0.44, 1.1), (0.8, 0.2, 1.6), (0.92, 0.52, 1), (0.14, 0.74, 1), (0.88, 0.76, 1.2)] where night > 0 {
                ctx.fill(disc(CGPoint(x: x * w, y: y * ground), r), with: .color(Palette.light.star.opacity(night)))
            }
            let r = min(reach * 0.17, ground * 0.2, 92), rx = min(reach * 0.36, 260), ry = ground * 0.74
            func arc(_ t: Double) -> CGPoint { CGPoint(x: reach / 2 - cos(.pi * t) * rx, y: ground - sin(.pi * t) * ry) }
            let sun = arc(at <= 2 ? 0.24 + at * 0.29 : 0.82 + (at - 2) * 0.4)
            if sun.y < ground + r { ctx.fill(disc(sun, r), with: .color(blend(orbs, at))) }
            if night > 0 { ctx.fill(moon(arc(-0.12 + 0.3 * night), r * 0.62), with: .color(Palette.light.star)) }
            func hill(_ a: CGFloat, _ c1: (CGFloat, CGFloat), _ m: (CGFloat, CGFloat), _ c2: (CGFloat, CGFloat), _ e: CGFloat) -> Path {
                Path { b in
                    b.move(to: CGPoint(x: 0, y: ground + a))
                    b.addQuadCurve(to: CGPoint(x: w * m.0, y: ground + m.1), control: CGPoint(x: w * c1.0, y: ground + c1.1))
                    b.addQuadCurve(to: CGPoint(x: w, y: ground + e), control: CGPoint(x: w * c2.0, y: ground + c2.1))
                    b.addLine(to: CGPoint(x: w, y: s.height))
                    b.addLine(to: CGPoint(x: 0, y: s.height))
                    b.closeSubpath()
                }
            }
            ctx.fill(hill(6, (0.24, -52), (0.56, -6), (0.8, 22), -30), with: .color(blend(hills, at).opacity(0.55)))
            ctx.fill(hill(-18, (0.3, 26), (0.62, -8), (0.84, -30), 4), with: .color(blend(hills, at)))
        }
    }
}

private struct Rise: ViewModifier {
    var i: Int
    @State private var up = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    func body(content: Content) -> some View {
        content.opacity(up ? 1 : 0).offset(y: up || reduced ? 0 : 18)
            .onAppear { withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: 0.42).delay(0.07 + Double(i) * 0.045)) { up = true } }
    }
}

struct Welcome: View {
    @Binding var pip: CGRect
    var finish: () -> Void
    @State private var step = 0
    @State private var pos = 0.0
    @State private var pull: CGFloat = 0
    @State private var hop: CGFloat = 0
    @State private var squash: CGFloat = 1
    @State private var ground: CGFloat = 0
    @State private var size = CGSize(width: 390, height: 800)
    @State private var tall: CGFloat = 200
    @State private var tried = false
    @State private var restoring = false
    @State private var editing: Panel?
    @State private var router = Router.shared
    @State private var store = Store.shared
    @Environment(\.accessibilityReduceMotion) private var reduced

    private let last = 3
    private var night: Bool { step == last }
    private var p: Palette { night ? .dark : .light }
    private var short: Bool { size.height < 700 }
    private var land: Bool { size.width > size.height && size.height < 520 }
    private var pad: Bool { size.width > 640 && !land }

    var body: some View {
        ZStack {
            Sky(pos: pos, ground: ground > 0 ? ground : size.height * 0.5, reach: land ? size.width * 0.4 : size.width).ignoresSafeArea().accessibilityHidden(true)
            if land {
                HStack(spacing: 0) {
                    stage.frame(width: size.width * 0.38).padding(.bottom, 30)
                    sheet
                }
                .onAppear { ground = size.height - 30 }
            } else {
                VStack(spacing: 10) {
                    stage
                    sheet.frame(maxWidth: pad ? 520 : .infinity).padding(.bottom, pad ? 40 : 0).ignoresSafeArea(edges: pad ? [] : .bottom)
                }
            }
        }
        .coordinateSpace(.named("welcome"))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .gesture(swipe)
        .sensoryFeedback(.selection, trigger: step)
        .overlay(alignment: .top) { ToastHost() }
        .sheet(item: $editing) { e in if case .edit(let id) = e { Editor(store.meds.find(id)) } else { Editor(nil) } }
        .restoring($restoring) { go(2) }
        .onChange(of: night, initial: true) { router.dusk = night }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 16).onChanged { g in
            guard abs(g.translation.width) > abs(g.translation.height) else { return }
            var x = -g.translation.width / size.width
            if x < 0 && step == 0 || x > 0 && step == last { x *= 0.3 }
            pull = x
            if !reduced { pos = Double(step) + x }
        }
        .onEnded { g in
            let far = -g.predictedEndTranslation.width / size.width
            go(pull != 0 && far > 0.4 ? step + 1 : pull != 0 && far < -0.4 ? step - 1 : step)
        }
    }

    private func go(_ to: Int) {
        let n = min(max(to, 0), last)
        let moved = n != step
        withAnimation(reduced ? nil : .spring(duration: 0.7, bounce: 0)) { pos = Double(n) }
        withAnimation(.spring(duration: 0.38, bounce: 0.12)) { pull = 0; step = n }
        guard moved else { return }
        Feels.sound(.whoosh)
        if reduced { return }
        Task {
            withAnimation(.easeOut(duration: 0.08)) { squash = 0.9 }
            try? await Task.sleep(for: .seconds(0.08))
            withAnimation(.easeOut(duration: 0.19)) { hop = -34; squash = 1.04 }
            try? await Task.sleep(for: .seconds(0.19))
            withAnimation(.spring(duration: 0.42, bounce: 0.45)) { hop = 0; squash = 1 }
        }
    }

    private var mood: Mood {
        switch step {
        case 0: .hello
        case 1: .idle
        case 2: store.meds.isEmpty ? .adding : .done
        default: tried ? .taken : router.allowed ? .done : .nudge
        }
    }

    private var stage: some View {
        GeometryReader { g in
            let room = g.size.height
            let preview = night && !land && room > 230
            let s = min(max(room * 0.86, 64), preview ? min(150, room - 150) : pad ? 280 : 240)
            ZStack(alignment: .bottom) {
                Pip(mood, size: s, poke: true)
                    .scaleEffect(x: 2 - squash, y: squash, anchor: .bottom)
                    .rotationEffect(.degrees(reduced ? 0 : -16 * pull), anchor: .bottom)
                    .offset(y: hop)
                    .background { GeometryReader { q in Color.clear.onChange(of: q.frame(in: .global), initial: true) { _, f in pip = f } } }
                if preview {
                    Preview(done: tried) { withAnimation(.snappy) { tried = true }; Feels.success(); Feels.sound(.taken) }
                        .frame(maxWidth: 420).padding(.horizontal, 16).padding(.top, 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .transition(reduced ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .frame(minHeight: 100)
    }

    private var sheet: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(0...last, id: \.self) { i in
                    Capsule().fill(p.line).overlay { Capsule().fill(p.pip).scaleEffect(x: min(max(pos - Double(i) + 1, 0), 1), anchor: .leading) }.clipShape(.capsule).frame(height: 4)
                }
            }
            .padding(.horizontal, 24).padding(.top, 22).padding(.bottom, 16)
            .accessibilityElement().accessibilityLabel("Step \(step + 1) of \(last + 1)")
            ScrollView {
                content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
            }
            .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
            .frame(height: land ? nil : min(tall, max(120, size.height - (short ? 262 : 370))))
            .id(step)
            .offset(x: -pull * size.width * 0.4).opacity(1 - min(0.8, abs(pull) * 1.1))
            .transition(.opacity)
            controls
        }
        .frame(maxHeight: land ? .infinity : nil)
        .background {
            Color.clear.glassEffect(.regular.tint(Palette.light.card.mix(with: Palette.dark.card, by: min(max(pos - 2, 0), 1)).opacity(0.72)), in: .rect(cornerRadius: 38))
        }
        .padding(land ? 10 : pad ? 0 : 8)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { if !land { ground = $0 } }
        .environment(\.palette, p).environment(\.colorScheme, night ? .dark : .light).foregroundStyle(p.ink)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: short ? 8 : 12) {
            Text(["Hi, I’m Pip", "When do you eat?", "What do you take?", router.allowed ? "You’re all set" : "Want a nudge?"][step])
                .font(.display(32, relativeTo: .largeTitle)).oneLine().accessibilityAddTraits(.isHeader).modifier(Rise(i: 0))
            Text([
                "I’ll help you take your medicines on time. Everything stays on this device.",
                "Doses can follow your meals and sleep. Move these to match your day.",
                store.meds.isEmpty ? "Tablets, insulin, creams and more. Add one now or later." : "Add as many as you need. You can change them later.",
                router.allowed ? "I’ll remind you at each time, and once more if you miss it." : "I’ll remind you at each time. Tap Taken up there to try it.",
            ][step]).foregroundStyle(p.soft).fixedSize(horizontal: false, vertical: true).modifier(Rise(i: 1))
            switch step {
            case 1:
                ForEach(Array(RoutineId.allCases.enumerated()), id: \.element) { i, r in
                    MealRow(id: r).padding(.leading, 14).padding(.trailing, 8).padding(.vertical, 4).background(p.milk, in: .rect(cornerRadius: 18)).modifier(Rise(i: 2 + i))
                }
            case 2:
                ForEach(Array(store.meds.enumerated()), id: \.element.id) { i, m in
                    Button { editing = .edit(m.id) } label: {
                        MedRow(m, note: shortSchedule(m.schedule).lowercased(), food: false, tile: p.card) { Image(systemName: "pencil").foregroundStyle(p.soft) }
                            .padding(10).padding(.trailing, 6).background(p.milk, in: .rect(cornerRadius: 20))
                    }
                    .buttonStyle(Pressable()).modifier(Rise(i: 2 + i))
                }
                Quiet(store.meds.isEmpty ? "Add a medicine" : "Add another", icon: "plus") { editing = .add }.modifier(Rise(i: 2 + store.meds.count))
            case 3:
                HStack(spacing: 12) {
                    Image(systemName: router.allowed ? "checkmark" : "bell").font(.system(size: 17, weight: .bold)).foregroundStyle(router.allowed ? p.onPip : p.ink)
                        .frame(width: 42, height: 42).background(router.allowed ? p.pip : p.card, in: .rect(cornerRadius: 14)).contentTransition(.symbolEffect(.replace))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Notifications").font(.ui(17, .bold)).oneLine()
                        Text(router.allowed ? "Allowed" : "To reach you on time").font(.ui(14)).foregroundStyle(p.soft).oneLine()
                    }
                    Spacer(minLength: 0)
                }
                .padding(10).background(p.milk, in: .rect(cornerRadius: 20)).modifier(Rise(i: 2))
            default: EmptyView()
            }
        }
        .padding(.horizontal, 24).frame(maxWidth: .infinity, alignment: .leading)
    }

    private var controls: some View {
        let layout = land || short || pad ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 10))
        return layout {
            if land || short || pad { other }
            Primary(step == 0 ? "Let’s set up" : step == 1 ? "That’s my day" : step == 2 ? (store.meds.isEmpty ? "Add later" : "Continue") : router.allowed ? "Open Tend" : "Turn on reminders") {
                if step < last { go(step + 1) } else if router.allowed { finish() } else { Task { await router.askPermission() } }
            }
            if !land, !short, !pad { other }
        }
        .padding(.horizontal, 24).padding(.top, 16).padding(.bottom, 20)
    }

    private var other: some View {
        let later = night && !router.allowed
        return Quiet(step == 0 ? (short || land || pad ? "Use a backup" : "I have a backup") : later ? "Not now" : "Back") {
            if step == 0 { restoring = true } else if later { finish() } else { go(step - 1) }
        }
    }
}

private struct Preview: View {
    var done: Bool
    var tap: () -> Void

    var body: some View {
        let p = Palette.dark
        let m = Store.shared.meds.first
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                StillPip(size: 32).environment(\.palette, .light).frame(width: 42, height: 42).background(p.sun, in: .rect(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Morning medicines").font(.ui(16, .bold)).oneLine()
                    Text(m.map { "\($0.name), \(medicineDose($0))" } ?? "Vitamin D3, 1 capsule").font(.ui(15)).foregroundStyle(p.soft).oneLine()
                }
                Spacer(minLength: 0)
                Text("now").font(.ui(13)).foregroundStyle(p.soft)
            }
            if done {
                Label("Just like that", systemImage: "checkmark").font(.ui(16, .bold)).foregroundStyle(p.pipInk).frame(minHeight: 44).padding(.leading, 6)
            } else {
                HStack(spacing: 8) {
                    ForEach(["Taken", "Snooze"], id: \.self) { t in
                        Button(action: tap) {
                            Text(t).font(.display(16, .bold)).foregroundStyle(t == "Taken" ? p.pipInk : p.ink).oneLine().frame(maxWidth: .infinity, minHeight: 44).background(t == "Taken" ? p.pipWash : p.card, in: .capsule)
                        }
                        .buttonStyle(Pressable()).accessibilityLabel("Try \(t)")
                    }
                }
            }
        }
        .foregroundStyle(p.ink).padding(14).background(p.night2, in: .rect(cornerRadius: 28))
    }
}
