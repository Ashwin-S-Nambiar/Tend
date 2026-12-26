import SwiftUI

struct Iris: Shape {
    var center: CGPoint
    var open: CGFloat

    var animatableData: CGFloat {
        get { open }
        set { open = newValue }
    }

    func path(in r: CGRect) -> Path {
        let far = hypot(max(center.x, r.width - center.x), max(center.y, r.height - center.y)) * open
        var path = Path(r)
        path.addEllipse(in: CGRect(x: center.x - far, y: center.y - far, width: far * 2, height: far * 2))
        return path
    }
}

struct RootView: View {
    @State private var store = Store.shared
    @State private var router = Router.shared
    @State private var splash = true
    @State private var leaving = false
    @State private var iris: CGFloat = 0
    @State private var pip = CGRect.zero
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var scheme: ColorScheme? {
        switch store.settings.theme {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var body: some View {
        let first = !store.settings.onboarded
        ZStack {
            if !first || leaving || router.dusk {
                Shell().ignoresSafeArea(.keyboard)
                    .accessibilityHidden(first)
            }
            if first || leaving {
                Welcome(pip: $pip, leaving: leaving, finish: leave)
                    .mask { Iris(center: CGPoint(x: pip.midX, y: pip.midY), open: reduced ? 0 : iris).fill(style: FillStyle(eoFill: true)).ignoresSafeArea() }
                    .opacity(reduced ? 1 - iris : 1)
                    .environment(\.colorScheme, router.dusk ? .dark : .light)
                    .allowsHitTesting(!leaving)
            }
            if leaving, !reduced { Carry(from: pip, target: { Router.shared.stage }) { router.landed = true } }
            if splash {
                Splash(target: { Router.shared.stage }, first: first) {
                    router.landed = true
                    splash = false
                }
            }
        }
        .modifier(Themed())
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .preferredColorScheme(first && !leaving ? (router.dusk ? .dark : .light) : router.sky ? .dark : scheme)
        .task {
            await router.readPermission()
            while !Task.isCancelled {
                router.tick()
                let s = 60 - Clock.now().timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                try? await Task.sleep(for: .seconds(s + 0.05))
            }
        }
    }

    private func leave() {
        if !reduced { router.landed = false }
        router.page = .today
        leaving = true
        Feels.success()
        Feels.sound(.taken)
        withAnimation(reduced ? .easeOut(duration: 0.25) : .timingCurve(0.5, 0, 0.15, 1, duration: 0.62)) { iris = 1 } completion: {
            leaving = false
            iris = 0
            router.landed = true
            router.dusk = false
        }
        store.settings { $0.onboarded = true }
    }
}

struct Landing: ViewModifier {
    var mood: Mood
    @State private var router = Router.shared
    @Environment(\.palette) private var p

    func body(content: Content) -> some View {
        content.opacity(router.landed ? 1 : 0)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { router.stage = ($0, mood) }
            .onChange(of: p.isDark, initial: true) { router.stageDark = p.isDark }
            .onChange(of: mood) { if let s = router.stage { router.stage = (s.rect, mood) } }
            .onDisappear { router.stage = nil }
    }
}

private struct Dawn: View, Animatable {
    var f: Double
    var from: CGPoint
    var to: CGPoint
    var sky: Color
    var opens: Bool

    var animatableData: Double {
        get { f }
        set { f = newValue }
    }

    var body: some View {
        Canvas { ctx, s in
            func disc(_ r: CGFloat) -> Path {
                let c = CGPoint(x: from.x + (to.x - from.x) * f, y: from.y + (to.y - from.y) * f)
                return Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }
            func swell(_ x: Double) -> Double { let t = min(max(x, 0), 1); return t * t * (3 - 2 * t) }
            let c = CGPoint(x: from.x + (to.x - from.x) * f, y: from.y + (to.y - from.y) * f)
            let far = hypot(max(c.x, s.width - c.x), max(c.y, s.height - c.y)) * 1.02
            let sun = 80 + (far - 80) * swell(f * 1.3)
            let hole = opens ? far * swell((f - 0.14) / 0.86) : 0
            var ring = disc(sun)
            if sun < far {
                var out = Path(CGRect(origin: .zero, size: s))
                out.addPath(disc(sun))
                ctx.fill(out, with: .color(sky), style: FillStyle(eoFill: true))
            }
            if hole > 0 { ring.addPath(disc(hole)) }
            ctx.fill(ring, with: .color(Palette.light.sun), style: FillStyle(eoFill: true))
        }
    }
}

private struct Arc: ViewModifier, Animatable {
    var f: Double
    var from: CGRect
    var to: CGRect

    var animatableData: Double {
        get { f }
        set { f = newValue }
    }

    func body(content: Content) -> some View {
        let grow = 1 + (to.width / max(from.width, 1) - 1) * f
        let lift = min(70, abs(to.midY - from.midY) * 0.25 + 24)
        content.scaleEffect(grow).position(x: from.midX + (to.midX - from.midX) * f, y: from.midY + (to.midY - from.midY) * f - sin(.pi * f) * lift)
    }
}

private struct Dye: ViewModifier, Animatable {
    var f: Double

    var animatableData: Double {
        get { f }
        set { f = newValue }
    }

    func body(content: Content) -> some View {
        content.environment(\.palette, .pip(min(max(f, 0), 1)))
    }
}

struct Carry: View {
    var from: CGRect
    var target: () -> (rect: CGRect, mood: Mood)?
    var done: () -> Void
    @State private var f = 0.0
    @State private var goal: (rect: CGRect, mood: Mood)?

    var body: some View {
        Pip(goal?.mood ?? .done, size: from.width).modifier(Dye(f: goal != nil && Router.shared.stageDark ? f : 0))
            .modifier(Arc(f: f, from: from, to: goal?.rect ?? from))
            .opacity(goal == nil ? 1 - f : 1)
            .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
            .task {
                goal = target()
                withAnimation(.spring(duration: 0.6, bounce: 0.12)) { f = 1 } completion: { done() }
            }
    }
}

@MainActor
private final class Steady: NSObject {
    private var done: CheckedContinuation<Void, Never>?
    private var first = 0.0
    private var last = 0.0
    private var calm = 0

    static func wait() async {
        let s = Steady()
        await withCheckedContinuation { c in
            s.done = c
            CADisplayLink(target: s, selector: #selector(tick)).add(to: .main, forMode: .common)
        }
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        if first == 0 { first = now }
        calm = last > 0 && now - last < 0.03 ? calm + 1 : 0
        last = now
        guard calm >= 3 || now - first > 0.7 else { return }
        link.invalidate()
        done?.resume()
        done = nil
    }
}

struct Splash: View {
    var target: () -> (rect: CGRect, mood: Mood)?
    var first: Bool
    var done: () -> Void
    @State private var goal: (rect: CGRect, mood: Mood)?
    @State private var f = 0.0
    @State private var squash: CGFloat = 1
    @State private var fade = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { g in
            let mid = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
            let home = CGRect(x: mid.x - 57, y: mid.y - 57, width: 114, height: 114)
            let to = goal?.rect ?? home
            ZStack {
                Dawn(f: f, from: mid, to: goal == nil ? mid : CGPoint(x: to.midX, y: to.midY), sky: scheme == .dark && !first ? Palette.dark.milk : Palette.light.milk, opens: !first)
                Pip(goal?.mood ?? .idle, size: 114).modifier(Dye(f: goal != nil && !first && Router.shared.stageDark ? f : 0))
                    .scaleEffect(x: 2 - squash, y: squash, anchor: UnitPoint(x: 0.5, y: 0.95))
                    .modifier(Arc(f: f, from: home, to: to))
                    .opacity(goal == nil ? 1 - f : 1)
            }
        }
        .ignoresSafeArea()
        .opacity(fade)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { await play() }
    }

    private func play() async {
        await Steady.wait()
        if reduced {
            withAnimation(.easeOut(duration: 0.2)) { fade = 0 } completion: { done() }
            return
        }
        withAnimation(.easeOut(duration: 0.09)) { squash = 0.88 }
        try? await Task.sleep(for: .milliseconds(90))
        goal = target()
        withAnimation(.spring(duration: 0.4, bounce: 0.35)) { squash = 1 }
        withAnimation(.spring(duration: 0.56, bounce: 0)) { f = 1 } completion: {
            if first {
                Router.shared.landed = true
                withAnimation(.easeOut(duration: 0.2)) { fade = 0 } completion: { done() }
            } else {
                done()
            }
        }
    }
}

struct Shell: View {
    @Environment(\.colorScheme) private var scheme
    @State private var router = Router.shared
    @State private var store = Store.shared
    @Environment(\.palette) private var p
    @Environment(\.horizontalSizeClass) private var size
    @Environment(\.verticalSizeClass) private var tall

    var body: some View {
        let roomy = size == .regular
        let t = store.today(at: router.now)
        let due = t.focus.flatMap { $0.isDue ? $0 : nil }
        TabView(selection: $router.page) {
            ForEach(Page.allCases) { page in
                Tab(page.rawValue, image: page.icon(router.page == page), value: page) {
                    screen(page, t)
                        .safeAreaInset(edge: .bottom) {
                            if roomy, page != .today, let due {
                                DueBar(slot: due, solid: true).frame(width: 400, height: 64).glassEffect(.regular, in: .capsule).padding(.bottom, 12)
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                        }
                        .animation(.smooth(duration: 0.35), value: due?.key)
                }
            }
        }
        .tabViewStyle(.tabBarOnly)
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: !roomy && tall != .compact && due != nil && router.page != .today) {
            if let due { DueBar(slot: due) }
        }
        .overlay(alignment: .bottom) {
            let night = t.night && router.page == .today
            ToastHost().environment(\.palette, night ? .dark : p).environment(\.colorScheme, night ? .dark : scheme)
                .padding(.bottom, roomy ? due != nil && router.page != .today ? 92 : 28 : 64)
        }
        .sheet(item: $router.panel) { panel in
            switch panel {
            case .dose(let key): DoseSheet(due: key)
            case .add: Editor(nil)
            case .edit(let id): Editor(store.meds.find(id))
            }
        }
        .sensoryFeedback(.selection, trigger: router.page)
        .environment(\.roomy, roomy)
    }

    @ViewBuilder private func screen(_ page: Page, _ t: TodayModel) -> some View {
        switch page {
        case .today: TodayView(t: t)
        case .medicines: MedicinesView()
        case .history: HistoryView()
        case .you: YouView()
        }
    }
}

struct DueBar: View {
    var slot: Slot
    var solid = false
    @State private var router = Router.shared
    @Environment(\.palette) private var p

    var body: some View {
        let open = Store.shared.open(slot, at: router.now)
        HStack(spacing: 10) {
            Pip(.due, size: 34)
            Button { router.show(.dose(slot.key)) } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text(slot.label).font(.display(15, .bold)).oneLine()
                    Text(slot.until.map { "snoozed to \(fmtTime($0))" } ?? "due \(fmtTime(slot.key))").font(.ui(12)).foregroundStyle(p.soft).oneLine()
                }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
            }
            .buttonStyle(.plain)
            let take = Button(takeLabel(open.count)) { router.act(Tend.take(Store.shared.state.book, open, slot.label)) }.font(.display(15, .bold)).oneLine()
            if solid {
                take.foregroundStyle(p.onPip).buttonStyle(.glassProminent).buttonBorderShape(.capsule).controlSize(.large).tint(p.pipDeep)
            } else {
                take.foregroundStyle(p.pipInk).buttonStyle(.plain).frame(minWidth: 60, minHeight: 44)
            }
        }
        .padding(.leading, 14).padding(.trailing, solid ? 8 : 14)
    }
}
