import SwiftUI

struct RootView: View {
    @State private var store = Store.shared
    @State private var router = Router.shared
    @State private var juggler = Juggler(first: !Store.shared.settings.onboarded)
    @State private var splash = true
    @State private var fade = 1.0
    @State private var leaving = false
    @State private var pip = CGRect.zero
    @State private var size = CGSize.zero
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
                Welcome(pip: $pip, juggler: juggler, leaving: leaving, finish: leave)
                    .environment(\.colorScheme, router.dusk ? .dark : .light)
                    .allowsHitTesting(!leaving)
                    .transition(.opacity)
            }
            if splash || juggler.on { Juggle(juggler: juggler).opacity(fade) }
        }
        .background { Color.clear.onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }.ignoresSafeArea() }
        .task { await open() }
        .modifier(Themed())
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .preferredColorScheme(first && !leaving ? (router.dusk ? .dark : .light) : router.sky && router.arrived ? .dark : scheme)
        .task {
            await router.readPermission()
            while !Task.isCancelled {
                router.tick()
                let s = 60 - Clock.now().timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                try? await Task.sleep(for: .seconds(s + 0.05))
            }
        }
    }

    private func open() async {
        await Juggler.ready()
        if reduced {
            juggler.skip()
            withAnimation(.easeOut(duration: 0.2)) { fade = 0 } completion: { splash = false }
        } else {
            splash = false
            juggler.play(store.settings.onboarded ? .back : .first, in: size)
        }
    }

    private func leave() {
        router.page = .today
        Feels.success()
        Feels.sound(.taken)
        guard !reduced else {
            withAnimation(.easeOut(duration: 0.25)) { store.settings { $0.onboarded = true } }
            router.dusk = false
            return
        }
        leaving = true
        juggler.play(.home, in: size, from: pip) {
            leaving = false
            router.dusk = false
            store.settings { $0.onboarded = true }
        }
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

struct Hero: ViewModifier {
    var scene: DayScene

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Router.shared.hero = ($0, scene) }
            .onChange(of: scene) { if let h = Router.shared.hero { Router.shared.hero = (h.rect, scene) } }
            .onDisappear { Router.shared.hero = nil }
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
                        .background { if page == .today { TabGlide() } }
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
