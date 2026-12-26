import SwiftUI
import UIKit

enum Style {
    static let easeOut = UnitCurve.bezier(startControlPoint: .init(x: 0.23, y: 1), endControlPoint: .init(x: 0.32, y: 1))

    @MainActor static func fonts() {
        func font(_ size: CGFloat, _ weight: UIFont.Weight, _ style: UIFont.TextStyle, max: CGFloat = 80) -> UIFont {
            let d = UIFontDescriptor(fontAttributes: [.family: "Gabarito", .traits: [UIFontDescriptor.TraitKey.weight: weight]])
            return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: d, size: size), maximumPointSize: max)
        }
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = [.font: font(34, .heavy, .largeTitle)]
        bar.titleTextAttributes = [.font: font(18, .bold, .headline)]
        UITabBarItem.appearance().setTitleTextAttributes([.font: font(11, .semibold, .caption2)], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: font(14, .semibold, .footnote, max: 15)], for: .normal)
    }
}

struct Themed: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let p = scheme == .dark ? Palette.dark : .light
        content.environment(\.palette, p).tint(p.pipInk).foregroundStyle(p.ink).font(.ui(17))
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    @Environment(\.palette) private var p

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(p.card, in: .rect(cornerRadius: 24))
    }
}

struct Heading: View {
    var text: String
    @Environment(\.palette) private var p

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.display(17, .bold)).foregroundStyle(p.soft).oneLine().accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
    }
}

struct Primary: View {
    var title: String
    var icon: String?
    var wide = true
    var least: CGFloat?
    var action: () -> Void
    @Environment(\.palette) private var p

    init(_ title: String, icon: String? = nil, wide: Bool = true, least: CGFloat? = nil, action: @escaping () -> Void) {
        (self.title, self.icon, self.wide, self.least, self.action) = (title, icon, wide, least, action)
    }

    var body: some View {
        Button(action: action) {
            label(title, icon).foregroundStyle(p.onPip).frame(minWidth: wide ? nil : least, maxWidth: wide ? .infinity : nil, minHeight: 34).padding(.horizontal, 4)
        }
        .buttonStyle(.glassProminent).buttonBorderShape(.capsule).tint(p.pipDeep)
    }
}

struct Quiet: View {
    var title: String
    var icon: String?
    var wide = true
    var least: CGFloat?
    var action: () -> Void
    @Environment(\.palette) private var p

    init(_ title: String, icon: String? = nil, wide: Bool = true, least: CGFloat? = nil, action: @escaping () -> Void) {
        (self.title, self.icon, self.wide, self.least, self.action) = (title, icon, wide, least, action)
    }

    var body: some View {
        Button(action: action) {
            label(title, icon).foregroundStyle(p.ink).frame(minWidth: wide ? nil : least, maxWidth: wide ? .infinity : nil, minHeight: 34).padding(.horizontal, 4)
        }
        .buttonStyle(.glass).buttonBorderShape(.capsule)
    }
}

private func label(_ title: String, _ icon: String?) -> some View {
    HStack(spacing: 8) {
        if let icon { Image(systemName: icon).font(.system(size: 15, weight: .bold)) }
        Text(title).oneLine()
    }
    .font(.display(17, .bold))
}

struct Pressable: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(.rect).scaleEffect(configuration.isPressed ? 0.98 : 1).opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

struct MedRow<Trailing: View>: View {
    var med: Medicine
    var amount: Double?
    var state: DoseState?
    var note: String?
    var food = true
    var tile: Color?
    @ViewBuilder var trailing: Trailing
    @Environment(\.palette) private var p

    init(_ med: Medicine, amount: Double? = nil, state: DoseState? = nil, note: String? = nil, food: Bool = true, tile: Color? = nil, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        (self.med, self.amount, self.state, self.note, self.food, self.tile) = (med, amount, state, note, food, tile)
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 12) {
            PillChip(med, size: 44, tile: tile)
            VStack(alignment: .leading, spacing: 1) {
                Text(med.name).font(.display(17, .bold)).strikethrough(state == .skipped).oneLine()
                Text([doseLine(med, food: food, amount: amount ?? med.amount), note].compactMap { $0 }.joined(separator: " · "))
                    .font(.ui(14)).foregroundStyle(p.soft).oneLine()
            }
            Spacer(minLength: 0)
            if state?.logged == true {
                Image(systemName: state == .taken ? "checkmark" : "minus").font(.system(size: 13, weight: .heavy)).foregroundStyle(p.pipInk)
                    .frame(width: 28, height: 28).background(p.pipWash, in: .circle)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
                    .accessibilityLabel(state == .taken ? "Taken" : "Skipped")
            }
            trailing
        }
        .foregroundStyle(p.ink)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

struct StatusDot: View {
    var status: EntryStatus
    @Environment(\.palette) private var p

    var body: some View {
        Group {
            switch status {
            case .taken: Circle().fill(p.pip)
            case .skipped: Circle().fill(p.lineStrong)
            default: Circle().strokeBorder(p.noon, lineWidth: 1.5)
            }
        }
        .frame(width: 8, height: 8).accessibilityHidden(true)
    }
}

struct TimePicker: View {
    var title: String
    var day: String
    var due: String?
    @State var time: String
    var save: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p

    private var hint: String {
        let when = relDay(day)
        let head = "\(fmtTime(time))\(when.first?.isNumber == true ? " on \(when)" : " \(when)")"
        guard let due else { return head + "." }
        let gap = toMin(time) - toMin(dueTime(due))
        return head + (gap == 0 ? ", when it was due." : ", \(fmtOffset(gap)) \(gap < 0 ? "before" : "after") due.")
    }

    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.display(22)).oneLine().accessibilityAddTraits(.isHeader)
            DatePicker("Time", selection: $time.asTime, displayedComponents: .hourAndMinute).datePickerStyle(.wheel).labelsHidden().frame(height: 180).clipped()
            Text(hint).font(.ui(15)).foregroundStyle(p.soft).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true)
            HStack(spacing: 10) {
                Quiet("Cancel") { dismiss() }
                Primary("Save") { save(time); dismiss() }
            }
        }
        .padding(20).padding(.top, 12)
        .fitted()
    }
}

extension Binding where Value == String {
    var asTime: Binding<Date> {
        Binding<Date>(
            get: { Calendar.current.startOfDay(for: .now).addingTimeInterval(Double(toMin(wrappedValue)) * 60) },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                wrappedValue = fromMin((c.hour ?? 0) * 60 + (c.minute ?? 0))
            }
        )
    }

    var asDay: Binding<Date> {
        Binding<Date>(
            get: { date(of: wrappedValue) },
            set: { d in
                let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
                wrappedValue = Civil(y: c.year!, m: c.month!, d: c.day!).key
            }
        )
    }
}

func date(of key: String) -> Date {
    let c = Civil(key)
    return Calendar.current.date(from: DateComponents(year: c.y, month: c.m, day: c.d, hour: 12)) ?? .now
}

private struct Fitted: ViewModifier {
    @State private var height: CGFloat = 320
    @Environment(\.roomy) private var roomy

    func body(content: Content) -> some View {
        Group {
            if roomy {
                content.frame(width: 440).fixedSize().presentationSizing(.fitted)
            } else {
                content.fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                    .presentationDetents([.height(height)])
                    .presentationDragIndicator(.visible)
            }
        }
        .modifier(Frosted())
        .modifier(Themed())
    }
}

struct Frosted: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.background((scheme == .dark ? Palette.dark : .light).milk.opacity(0.62), ignoresSafeAreaEdges: .all)
    }
}

extension EnvironmentValues {
    @Entry var roomy = false
}

extension View {
    func fitted() -> some View { modifier(Fitted()) }

    func night() -> some View { environment(\.colorScheme, .dark).environment(\.palette, .dark).foregroundStyle(Palette.dark.ink) }

    func page(_ title: String, _ subtitle: String? = nil) -> some View { modifier(PageTitle(title: title, subtitle: subtitle)) }

    func gutters(_ cap: CGFloat = 720) -> some View { modifier(Gutters(cap: cap)) }

    func column(_ width: CGFloat = 640) -> some View { frame(maxWidth: width).frame(maxWidth: .infinity) }
}

private struct PageTitle: ViewModifier {
    var title: String
    var subtitle: String?
    @Environment(\.palette) private var p
    @Environment(\.roomy) private var roomy

    func body(content: Content) -> some View {
        if roomy {
            content.navigationTitle(title).toolbarTitleDisplayMode(.inline).toolbar {
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }.sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .topBarLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        head(26)
                        if let subtitle { Text(subtitle).font(.ui(13, .medium)).foregroundStyle(p.soft).oneLine() }
                    }
                    .fixedSize().padding(.leading, 6)
                }
                .sharedBackgroundVisibility(.hidden)
            }
        } else if let subtitle {
            content.navigationTitle(title).toolbarTitleDisplayMode(.inlineLarge).toolbar {
                ToolbarItem(placement: .largeTitle) {
                    VStack(alignment: .leading, spacing: -2) {
                        head(27)
                        Text(subtitle).font(.ui(13, .medium)).foregroundStyle(p.soft).oneLine()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } else {
            content.navigationTitle(title).toolbarTitleDisplayMode(.inlineLarge)
        }
    }

    private func head(_ size: CGFloat) -> some View {
        Text(title).font(.display(size, .heavy)).foregroundStyle(p.ink).oneLine().accessibilityAddTraits(.isHeader)
    }
}

struct TopInset: ViewModifier {
    var on: Bool
    var rest: CGFloat = 0
    var lift: CGFloat = 28
    @State private var scrolled = false

    func body(content: Content) -> some View {
        content.contentMargins(.top, on ? -lift : rest, for: .scrollContent)
            .scrollEdgeEffectHidden(on && !scrolled, for: .top)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 6 } action: { scrolled = $1 }
    }
}

struct ListSides: ViewModifier {
    @Environment(\.verticalSizeClass) private var tall

    func body(content: Content) -> some View {
        content.contentMargins(.horizontal, tall == .compact ? nil : 16, for: .scrollContent)
    }
}

private struct Gutters: ViewModifier {
    var cap: CGFloat
    @State private var width: CGFloat = 390

    func body(content: Content) -> some View {
        content.contentMargins(.horizontal, max(16, (width - cap) / 2), for: .scrollContent)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

struct ToastHost: View {
    @State private var router = Router.shared
    @Environment(\.palette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack {
            if let t = router.toast {
                HStack(spacing: 12) {
                    Text(t.text).font(.ui(15, .semibold)).oneLine()
                    if let undo = t.undo {
                        Button("Undo") {
                            withAnimation(.smooth) { undo(); router.toast = nil }
                            router.tick()
                            Feels.tap()
                        }
                        .font(.display(15, .bold)).foregroundStyle(p.pipInk).frame(minHeight: 44).buttonStyle(.plain)
                    }
                }
                .foregroundStyle(p.ink)
                .padding(.horizontal, 20).frame(minHeight: 48)
                .glassEffect(.regular.interactive(), in: .capsule)
                .padding(.horizontal, 16)
                .transition(reduced ? .opacity : .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.9)))
                .id(t.id)
                .task(id: t.id) {
                    try? await Task.sleep(for: .seconds(t.undo == nil ? 3 : 5))
                    if !Task.isCancelled { withAnimation(.snappy) { router.toast = nil } }
                }
            }
        }
    }
}

@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
