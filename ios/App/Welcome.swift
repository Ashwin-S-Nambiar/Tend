import SwiftUI

private let skies = [0xFFC845, 0xFFCDB6, 0xC3E4F9, 0x182544].map { Color(UInt32($0)) }
private let hills = [0xF2B22E, 0xFFAF8D, 0x9DD2F4, 0x22335C].map { Color(UInt32($0)) }
private let orbs = [0xFFE9A6, 0xFF8B5E, 0x7CC4F0, 0xFFE38A].map { Color(UInt32($0)) }
private let stars = [(0.08, 0.2, 1.6), (0.2, 0.5, 1.1), (0.33, 0.12, 1.3), (0.47, 0.34, 1), (0.6, 0.08, 1.4), (0.68, 0.44, 1.1), (0.8, 0.2, 1.6), (0.92, 0.52, 1), (0.14, 0.74, 1), (0.88, 0.76, 1.2)]

private struct Sky: View, Animatable {
    var pos: Double
    var ground: CGFloat
    var reach: CGFloat
    var clear = CGSize.zero
    var up = 1.0
    var launch = Palette.light.milk

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, CGFloat> {
        get { AnimatablePair(AnimatablePair(pos, up), ground) }
        set { (pos, up, ground) = (newValue.first.first, newValue.first.second, newValue.second) }
    }

    var body: some View {
        Canvas { ctx, s in
            let at = min(max(pos, 0), 3), w = s.width, reach = min(reach, w)
            let r = min(reach * 0.17, ground * 0.2, 92), rx = min(reach * 0.36, 260), ry = max(0, min(ground * 0.74, ground - r - clear.height - 12))
            func disc(_ c: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) }
            func arc(_ t: Double) -> CGPoint { CGPoint(x: max(reach / 2 - cos(.pi * t) * rx, clear.width > 0 ? clear.width + r + 6 : -r), y: ground - sin(.pi * t) * ry) }
            func orb(_ k: Int, _ push: Double) -> CGPoint { arc([0.24, 0.53, 0.82, 0.18][k] + push) }
            func hill(_ a: CGFloat, _ c1: (CGFloat, CGFloat), _ m: (CGFloat, CGFloat), _ c2: (CGFloat, CGFloat), _ e: CGFloat) -> Path {
                Path { b in
                    let ground = ground + (1 - up) * (s.height - ground + 80)
                    b.move(to: CGPoint(x: 0, y: ground + a))
                    b.addQuadCurve(to: CGPoint(x: w * m.0, y: ground + m.1), control: CGPoint(x: w * c1.0, y: ground + c1.1))
                    b.addQuadCurve(to: CGPoint(x: w, y: ground + e), control: CGPoint(x: w * c2.0, y: ground + c2.1))
                    b.addLine(to: CGPoint(x: w, y: s.height))
                    b.addLine(to: CGPoint(x: 0, y: s.height))
                    b.closeSubpath()
                }
            }
            func paint(_ c: inout GraphicsContext, _ k: Int, _ push: Double) {
                c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(up < 1 ? launch.mix(with: skies[k], by: min(max(up * 1.2, 0), 1)) : skies[k]))
                var at = orb(k, push)
                at.y -= (1 - up) * (at.y + r + 20)
                if k == 3 {
                    for (x, y, r) in stars { c.fill(disc(CGPoint(x: x * w, y: y * ground), r), with: .color(orbs[3])) }
                    c.fill(moon(at, r * 0.62), with: .color(orbs[3]))
                } else {
                    c.fill(disc(at, r), with: .color(orbs[k]))
                }
                c.fill(hill(6, (0.24, -52), (0.56, -6), (0.8, 22), -30), with: .color(hills[k].opacity(0.55)))
                c.fill(hill(-18, (0.3, 26), (0.62, -8), (0.84, -30), 4), with: .color(hills[k]))
            }
            let i = min(Int(at), 2), f = at - Double(i)
            paint(&ctx, i, f * 0.1)
            guard f > 0.001 else { return }
            let c = orb(i, f * 0.1), open = f * f * (3 - 2 * f)
            let far = hypot(max(c.x, w - c.x), max(c.y, s.height - c.y))
            let edge = r + (far - r) * open
            ctx.fill(disc(c, edge + 34 * sin(.pi * open)), with: .color(orbs[i].opacity(0.75)))
            ctx.clip(to: disc(c, edge))
            paint(&ctx, i + 1, -0.12 * (1 - open))
        }
    }
}

struct Track: View, Animatable {
    static let star = Color(0x5C7FB8)
    static func key(_ i: Int) -> String { "bead\(i)" }
    static func spot(_ i: Int, in r: CGRect) -> CGPoint { CGPoint(x: r.minX + 25 + (r.width - 50) / 3 * CGFloat(i), y: r.midY) }

    var pos: Double
    @Environment(\.palette) private var p

    var animatableData: Double {
        get { pos }
        set { pos = newValue }
    }

    var body: some View {
        let flying = Router.shared.flying
        Canvas { ctx, s in
            let bead: CGFloat = 17, pad: CGFloat = 8, mid = s.height / 2
            let step = (s.width - bead * 2 - pad * 2) / 3
            func x(_ i: Double) -> CGFloat { pad + bead + step * i }
            let tones = [p.sun, p.noon, p.dusk]
            for i in 0..<3 {
                let a = x(Double(i)) + 21, b = x(Double(i + 1)) - 21
                func bar(_ to: CGFloat) -> Path { Path(roundedRect: CGRect(x: a, y: mid - 2, width: max(0, to - a), height: 4), cornerRadius: 2) }
                ctx.fill(bar(b), with: .color(p.line))
                let done = min(max(pos - Double(i), 0), 1)
                if done > 0 { ctx.fill(bar(a + (b - a) * done), with: .color(tones[i])) }
            }
            var lifted = ctx
            lifted.addFilter(.shadow(color: .black.opacity(p.isDark ? 0.4 : 0.14), radius: 5, y: 2))
            let at = CGPoint(x: x(min(max(pos, 0), 3)), y: mid)
            lifted.fill(Path(ellipseIn: CGRect(x: at.x - bead, y: mid - bead, width: bead * 2, height: bead * 2)), with: .color(p.isDark ? p.night2 : .white))
            var q = p
            if !p.isDark { q.star = Self.star }
            for (i, scene) in [DayScene.morning, .afternoon, .evening, .night].enumerated() where !flying.contains(Self.key(i)) {
                let near = max(0, 1 - abs(pos - Double(i)))
                let size = 17 + 5 * near
                var c = ctx
                c.opacity = pos > Double(i) - 0.5 ? 1 : 0.4
                c.translateBy(x: x(Double(i)) - size / 2, y: mid - size / 2)
                c.scaleBy(x: size / 26, y: size / 26)
                drawSceneIcon(&c, scene, q)
            }
        }
        .frame(height: 46)
    }
}

private struct Rise: ViewModifier {
    var i: Int
    var from: CGFloat
    @State private var up = false
    @State private var late = !Router.shared.arrived
    @Environment(\.accessibilityReduceMotion) private var reduced

    func body(content: Content) -> some View {
        content.opacity(up ? 1 : 0).offset(x: up || reduced || late ? 0 : from, y: late && !up && !reduced ? 26 : 0)
            .onChange(of: Router.shared.arrived, initial: true) {
                guard Router.shared.arrived, !up else { return }
                withAnimation(.spring(duration: 0.46, bounce: 0).delay((late ? 0.28 : 0.06) + Double(i) * 0.035)) { up = true }
            }
    }
}

private struct Gone: ViewModifier {
    var x: CGFloat
    var on: Bool

    func body(content: Content) -> some View { content.offset(x: on ? x : 0).blur(radius: on ? 5 : 0).opacity(on ? 0 : 1) }
}

struct Welcome: View {
    @Binding var pip: CGRect
    var juggler: Juggler
    var leaving: Bool
    var finish: () -> Void
    @State private var step = 0
    @State private var pos = 0.0
    @State private var pull: CGFloat = 0
    @State private var hop: CGFloat = 0
    @State private var squash: CGFloat = 1
    @State private var ground: CGFloat = 0
    @State private var clear = CGSize.zero
    @State private var size = CGSize(width: 390, height: 800)
    @State private var talls: [Int: CGFloat] = [:]
    @State private var way: CGFloat = 1
    @State private var name = Store.shared.settings.name
    @FocusState private var typing: Bool
    @State private var keyboard = false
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
    private var alone: Bool { land && typing && keyboard }

    var body: some View {
        ZStack {
            Sky(pos: pos, ground: ground > 0 ? ground : size.height * 0.5, reach: land ? size.width * 0.4 : size.width, clear: clear, up: router.arrived || leaving || reduced ? 1 : 0, launch: Juggle.ground)
                .animation(leaving ? nil : .spring(duration: 0.72, bounce: 0), value: router.arrived)
                .modifier(Daybreak(juggler: juggler)).ignoresSafeArea().accessibilityHidden(true)
            if land {
                HStack(spacing: 0) {
                    stage.frame(width: size.width * 0.38).padding(.bottom, 30)
                    sheet
                }
                .onAppear { ground = size.height - 30 }
            } else {
                VStack(spacing: 10) {
                    stage
                    sheet.frame(maxWidth: pad ? 600 : .infinity).padding(.bottom, pad ? 40 : 0).ignoresSafeArea(.container, edges: pad ? [] : .bottom).layoutPriority(1)
                }
            }
        }
        .coordinateSpace(.named("welcome"))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { if !typing || $0.width != size.width { size = $0 } }
        .onGeometryChange(for: CGSize.self) { CGSize(width: $0.safeAreaInsets.leading, height: $0.safeAreaInsets.top) } action: { clear = $0 }
        .onTapGesture { typing = false }
        .onChange(of: typing) { if !typing { keep() } }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { n in
            keyboard = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect ?? .zero).height > 120
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboard = false }
        .gesture(swipe)
        .sensoryFeedback(.selection, trigger: step)
        .overlay(alignment: .top) { ToastHost(edge: .top) }
        .sheet(item: $editing) { e in if case .edit(let id) = e { Editor(store.meds.find(id)) } else { Editor(nil) } }
        .restoring($restoring) { name = store.settings.name; go(2) }
        .onChange(of: night, initial: true) { router.dusk = night }
    }

    private var down: Bool { !router.arrived && !leaving && !reduced }
    private var fall: CGFloat { land ? size.height + 40 : max(300, size.height - ground + 200) }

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

    private func keep() {
        name = tidyName(name)
        if name != store.settings.name { store.settings { $0.name = name } }
    }

    private func go(_ to: Int) {
        let n = min(max(to, 0), last)
        let moved = n != step
        if moved { way = n > step ? 1 : -1; typing = false; keep() }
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
        case 0: typing ? .adding : name.isEmpty && router.landed ? .hello : .done
        case 1: .idle
        case 2: store.meds.isEmpty ? .adding : .done
        default: tried ? .taken : router.allowed ? .done : .nudge
        }
    }

    private var stage: some View {
        GeometryReader { g in
            let room = g.size.height
            let preview = night && !land && room > 230
            let full: CGFloat = pad ? 280 : 240
            let s = min(max(room * 0.86, 64), preview ? min(150, room - 150) : full)
            ZStack(alignment: .bottom) {
                Pip(mood, size: full, poke: true).environment(\.palette, .light).scaleEffect(s / full).frame(width: s, height: s)
                    .opacity(router.landed && !leaving || reduced ? 1 : 0).animation(nil, value: leaving)
                    .scaleEffect(x: 2 - squash, y: squash, anchor: .bottom)
                    .rotationEffect(.degrees(reduced ? 0 : -16 * pull), anchor: .bottom)
                    .offset(y: hop * s / full)
                    .background { GeometryReader { q in Color.clear.onChange(of: q.frame(in: .global), initial: true) { _, f in
                        pip = f
                        if !router.landed, !leaving { router.stage = (f, .done) }
                    } } }
                if preview, !leaving {
                    Preview(done: tried) { withAnimation(.snappy) { tried = true }; Feels.success(); Feels.sound(.taken) }
                        .frame(maxWidth: 420).padding(.horizontal, 16).padding(.top, 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .transition(reduced ? .opacity : .offset(y: -20).combined(with: .scale(scale: 0.86, anchor: .top)).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .animation(reduced ? nil : .spring(duration: 0.46, bounce: 0), value: room)
            .animation(.easeIn(duration: 0.2), value: leaving)
        }
        .frame(minHeight: typing ? 72 : short ? 84 : 132)
    }

    private var sheet: some View {
        VStack(spacing: 0) {
            if !alone { Track(pos: pos)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { router.track = $0.offsetBy(dx: 0, dy: down ? -fall : 0) }
                .padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 8)
                .accessibilityElement().accessibilityLabel("Step \(step + 1) of \(last + 1)") }
            ScrollView {
                ZStack(alignment: .top) {
                    content(step)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { [step] h in
                            withAnimation(talls.isEmpty || reduced ? nil : .spring(duration: 0.46, bounce: 0)) { talls[step] = h }
                        }
                        .id(step)
                        .transition(reduced ? .opacity : .asymmetric(insertion: .identity, removal: .modifier(active: Gone(x: -36 * way, on: true), identity: Gone(x: 0, on: false))))
                }
            }
            .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            .frame(maxHeight: land ? .infinity : talls[step] ?? talls.values.max() ?? 220)
            .mask { VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 14) } }
            .offset(x: -pull * size.width * 0.4).opacity(1 - min(0.8, abs(pull) * 1.1))
            if !alone { controls }
        }
        .frame(maxHeight: land ? .infinity : nil)
        .clipShape(.rect(cornerRadius: 38))
        .background {
            Color.clear.glassEffect(.regular.tint(Palette.light.card.mix(with: Palette.dark.card, by: min(max(pos - 2, 0), 1)).opacity(0.72)), in: .rect(cornerRadius: 38))
        }
        .geometryGroup()
        .offset(y: down || leaving ? fall : 0)
        .animation(leaving ? .timingCurve(0.5, 0, 0.9, 0.6, duration: 0.33).delay(0.12) : .spring(duration: 0.56, bounce: 0.1).delay(0.06), value: down || leaving)
        .padding(land ? 10 : pad ? 0 : 8)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { y in
            if !land { withAnimation(ground == 0 || reduced ? nil : .spring(duration: 0.46, bounce: 0)) { ground = y } }
        }
        .environment(\.palette, p).environment(\.colorScheme, night ? .dark : .light).foregroundStyle(p.ink)
    }

    private func content(_ step: Int) -> some View {
        VStack(alignment: .leading, spacing: short ? 8 : 12) {
            if !alone { Text(["Hi, I’m Pip", "When do you eat?", "What do you take?", router.allowed ? store.settings.name.isEmpty ? "You’re all set" : "All set, \(store.settings.name)" : "Want a nudge?"][step])
                .font(.display(32, relativeTo: .largeTitle)).oneLine().accessibilityAddTraits(.isHeader).modifier(Rise(i: 0, from: 44 * way)) }
            if !alone { Text([
                "I’ll help you take your medicines on time. What should I call you?",
                "Doses can follow your meals and sleep. Set your usual times.",
                store.meds.isEmpty ? "Tablets, insulin, creams and more. Add one now or later." : "Add as many as you need. You can change them later.",
                router.allowed || land ? "I’ll remind you at each time, and again if you miss it." : "I’ll remind you at each time. Tap Taken up there to try it.",
            ][step]).foregroundStyle(p.soft).fixedSize(horizontal: false, vertical: true).modifier(Rise(i: 1, from: 44 * way)) }
            switch step {
            case 0:
                HStack(spacing: 12) {
                    Glyph(.icYou, size: 24).foregroundStyle(p.pipInk)
                    TextField("Your name", text: $name, prompt: Text("Your name, if you like").foregroundStyle(p.soft)).focused($typing).font(.ui(18, .medium))
                        .textContentType(.givenName).textInputAutocapitalization(.words).autocorrectionDisabled().submitLabel(.done)
                }
                .padding(.horizontal, 16).frame(minHeight: 56).background(p.milk, in: .rect(cornerRadius: 20))
                .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(p.pip, lineWidth: 2).opacity(typing ? 1 : 0) }
                .animation(.easeOut(duration: 0.16), value: typing)
                .contentShape(.rect).onTapGesture { typing = true }.modifier(Rise(i: 2, from: 44 * way))
            case 1:
                ForEach(Array(RoutineId.allCases.enumerated()), id: \.element) { i, r in
                    MealRow(id: r, wait: 0.8 + Double(i) * 0.08).padding(.leading, 14).padding(.trailing, 8).padding(.vertical, 4).background(p.milk, in: .rect(cornerRadius: 18)).modifier(Rise(i: 2 + i, from: 44 * way))
                }
            case 2:
                ForEach(Array(store.meds.enumerated()), id: \.element.id) { i, m in
                    Button { editing = .edit(m.id) } label: {
                        MedRow(m, note: shortSchedule(m.schedule).lowercased(), food: false, tile: p.card) { Glyph(.icEdit, size: 20).foregroundStyle(p.soft) }
                            .padding(10).padding(.trailing, 6).background(p.milk, in: .rect(cornerRadius: 20))
                    }
                    .buttonStyle(Pressable()).modifier(Rise(i: 2 + i, from: 44 * way))
                }
                Quiet(store.meds.isEmpty ? "Add a medicine" : "Add another", icon: .icPlus) { editing = .add }.modifier(Rise(i: 2 + store.meds.count, from: 44 * way))
            case 3:
                HStack(spacing: 12) {
                    ZStack {
                        Glyph(.icBell, size: 25).foregroundStyle(p.pipInk).opacity(router.allowed ? 0 : 1).scaleEffect(router.allowed ? 0.5 : 1)
                        if router.allowed { Tick(size: 32) }
                    }
                    .frame(width: 44, height: 44).background(router.allowed ? .clear : p.card, in: .rect(cornerRadius: 15))
                    .animation(.spring(duration: 0.35, bounce: 0.2), value: router.allowed)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Notifications").font(.ui(17, .bold)).oneLine()
                        Text(router.allowed ? "Allowed" : "To reach you on time").font(.ui(14)).foregroundStyle(p.soft).oneLine()
                    }
                    Spacer(minLength: 0)
                }
                .padding(10).background(p.milk, in: .rect(cornerRadius: 20)).modifier(Rise(i: 2, from: 44 * way))
            default: EmptyView()
            }
        }
        .padding(.top, alone ? 42 : 0).padding(.bottom, 14).padding(.horizontal, 24).frame(maxWidth: .infinity, alignment: .leading)
    }

    private var controls: some View {
        let layout = land || short || pad ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 6))
        return layout {
            if land || (short && !typing) || pad { other }
            Primary(step == 0 ? (typing ? "Done" : "Let’s set up") : step == 1 ? "That’s my day" : step == 2 ? (store.meds.isEmpty ? "Add later" : "Continue") : router.allowed ? "Open Tend" : "Turn on reminders") {
                if typing { typing = false } else if step < last { go(step + 1) } else if router.allowed { finish() } else { Task { await router.askPermission() } }
            }
            if !land, !short, !pad, !typing { other }
        }
        .padding(.horizontal, 24).padding(.top, 2).padding(.bottom, 20)
    }

    @ViewBuilder private var other: some View {
        let later = night && !router.allowed
        let row = short || land || pad
        let title = step == 0 ? (row ? "Use a backup" : "I have a backup") : later ? "Not now" : "Back"
        let act = { if step == 0 { restoring = true } else if later { finish() } else { go(step - 1) } }
        if row {
            Quiet(title, action: act)
        } else {
            Button(action: act) { Text(title).font(.display(17, .semibold)).foregroundStyle(p.soft).oneLine().frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }
                .buttonStyle(Pressable())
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
                HStack(spacing: 10) { Tick(size: 24); Text("Just like that").font(.ui(16, .bold)).foregroundStyle(p.pipInk) }.frame(minHeight: 44).padding(.leading, 6)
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
