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
            if !first || leaving {
                Shell().scaleEffect(leaving && !reduced ? 0.94 + 0.06 * iris : 1)
            }
            if first || leaving {
                Welcome(pip: $pip, finish: leave)
                    .mask { Iris(center: CGPoint(x: pip.midX, y: pip.midY), open: reduced ? 0 : iris).fill(style: FillStyle(eoFill: true)).ignoresSafeArea() }
                    .opacity(reduced ? 1 - iris : 1)
                    .environment(\.colorScheme, .light)
                    .allowsHitTesting(!leaving)
            }
            if splash { Splash(target: first ? pip : nil) { splash = false } }
        }
        .ignoresSafeArea(.keyboard)
        .modifier(Themed())
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .preferredColorScheme(first && !leaving ? (router.dusk ? .dark : .light) : scheme)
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
        leaving = true
        Feels.success()
        Feels.sound(.taken)
        withAnimation(.timingCurve(0.45, 0, 0.2, 1, duration: reduced ? 0.25 : 0.7)) { iris = 1 } completion: {
            leaving = false
            iris = 0
        }
        store.settings { $0.onboarded = true }
    }
}

struct Splash: View {
    var target: CGRect?
    var done: () -> Void
    @State private var y: CGFloat = 0
    @State private var squash: CGFloat = 1
    @State private var name = 0.0
    @State private var lift: CGFloat = 0
    @State private var fade = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { g in
            let mid = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
            let grow = target.map { 1 + ($0.width / 114 - 1) * lift } ?? 1
            let to = target ?? .zero
            ZStack {
                (scheme == .dark && target == nil ? Palette.dark.milk : Palette.light.milk)
                Circle().fill(Palette.light.sun).frame(width: 160, height: 160)
                    .scaleEffect(target == nil ? 1 - 0.1 * lift : 1 + lift * hypot(mid.x, mid.y) / 72)
                    .offset(x: target == nil ? 60 * lift : 0, y: target == nil ? -150 * lift : 0)
                StillPip(size: 114).environment(\.palette, .light)
                    .scaleEffect(x: (2 - squash) * grow, y: squash * grow, anchor: UnitPoint(x: 0.5, y: 0.95))
                    .offset(
                        x: target == nil ? 60 * lift : (to.midX - mid.x) * lift,
                        y: y + (target == nil ? -150 * lift : (to.midY - mid.y + (grow - 1) * 51) * lift)
                    )
                Text("Tend").font(.display(30)).foregroundStyle(scheme == .dark && target == nil ? Palette.dark.ink : Palette.light.ink)
                    .opacity(name * max(0, 1 - lift * 3)).offset(y: 116 + (1 - name) * 8)
            }
            .position(mid)
        }
        .ignoresSafeArea()
        .opacity(fade)
        .accessibilityElement().accessibilityLabel("Tend is opening")
        .task { await play() }
    }

    private func play() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        if reduced {
            await wait(0.2)
            withAnimation(.easeOut(duration: 0.22)) { fade = 0 }
            await wait(0.24)
            return done()
        }
        await wait(0.1)
        withAnimation(.easeOut(duration: 0.11)) { squash = 0.9 }
        await wait(0.11)
        withAnimation(.easeOut(duration: 0.2)) { y = -30; squash = 1.05 }
        withAnimation(.smooth(duration: 0.3).delay(0.12)) { name = 1 }
        await wait(0.2)
        withAnimation(.spring(duration: 0.42, bounce: 0.4)) { y = 0; squash = 1 }
        await wait(0.5)
        if target != nil {
            withAnimation(.smooth(duration: 0.62)) { lift = 1 }
            await wait(0.62)
            withAnimation(.easeOut(duration: 0.16)) { fade = 0 }
            await wait(0.18)
        } else {
            withAnimation(.smooth(duration: 0.34)) { lift = 1 }
            withAnimation(.easeOut(duration: 0.26).delay(0.08)) { fade = 0 }
            await wait(0.36)
        }
        done()
    }
}

struct Shell: View {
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
                Tab(page.rawValue, systemImage: page.icon, value: page) {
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
        .overlay(alignment: .bottom) { ToastHost().padding(.bottom, roomy ? due != nil && router.page != .today ? 92 : 28 : 64) }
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
