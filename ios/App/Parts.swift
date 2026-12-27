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
    var icon: ImageResource?
    var wide = true
    var least: CGFloat?
    var action: () -> Void
    @Environment(\.palette) private var p
    @Environment(\.isEnabled) private var live

    init(_ title: String, icon: ImageResource? = nil, wide: Bool = true, least: CGFloat? = nil, action: @escaping () -> Void) {
        (self.title, self.icon, self.wide, self.least, self.action) = (title, icon, wide, least, action)
    }

    var body: some View {
        Button(action: action) {
            label(title, icon, badge: icon == .icCheck).foregroundStyle(live ? p.onPip : p.soft).frame(minWidth: wide ? nil : least, maxWidth: wide ? .infinity : nil, minHeight: 38).padding(.horizontal, 6)
        }
        .buttonStyle(.glassProminent).buttonBorderShape(.capsule).tint(p.pipDeep)
    }
}

struct Quiet: View {
    var title: String
    var icon: ImageResource?
    var wide = true
    var least: CGFloat?
    var tone: Color?
    var action: () -> Void
    @Environment(\.palette) private var p

    init(_ title: String, icon: ImageResource? = nil, wide: Bool = true, least: CGFloat? = nil, tone: Color? = nil, action: @escaping () -> Void) {
        (self.title, self.icon, self.wide, self.least, self.tone, self.action) = (title, icon, wide, least, tone, action)
    }

    var body: some View {
        Button(action: action) {
            label(title, icon).foregroundStyle(p.pipInk).frame(minWidth: wide ? nil : least, maxWidth: wide ? .infinity : nil, minHeight: 38).padding(.horizontal, 4)
        }
        .buttonStyle(.glass(.regular.tint(tone ?? p.pipWash))).buttonBorderShape(.capsule)
    }
}

private func label(_ title: String, _ icon: ImageResource?, badge: Bool = false) -> some View {
    HStack(spacing: 9) {
        if badge { ButtonTick() } else if let icon { Glyph(icon, size: 21) }
        Text(title).oneLine().id(title).transition(.swap)
    }
    .font(.display(17, .bold))
}

struct Pressable: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(.rect).scaleEffect(configuration.isPressed ? 0.98 : 1).opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

struct NameLine: View {
    var name: String
    var dose: String
    var font: Font = .display(17, .bold)
    var struck = false
    @Environment(\.palette) private var p

    var body: some View {
        let title = Text(name).font(font).strikethrough(struck)
        let amount = Text(verbatim: keepTogether(dose)).font(.ui(14, .semibold)).foregroundStyle(p.soft)
        (dose.isEmpty ? title : Text("\(title)\u{2002}\(amount)")).noteLines()
    }
}

struct Note: View {
    var text: String

    init(_ text: String) { self.text = text }

    var body: some View { Text(verbatim: keepTogether(text.capitalizedFirst)).noteLines() }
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
                let under = doseNote(med, food: food, extra: note)
                NameLine(name: med.name, dose: doseText(med, amount), struck: state == .skipped)
                if !under.isEmpty { Note(under).font(.ui(14)).foregroundStyle(p.soft) }
            }
            Spacer(minLength: 0)
            if state?.logged == true {
                Tick(size: 28, skipped: state == .skipped).transition(.opacity)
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

extension AnyTransition {
    static let swap = asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.24).delay(0.1)), removal: .opacity.animation(.easeOut(duration: 0.12)))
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
    @State private var bottom: CGFloat = 0
    @Environment(\.palette) private var p
    @Environment(\.roomy) private var roomy

    func body(content: Content) -> some View {
        if roomy {
            content.environment(\.barBottom, bottom).navigationTitle(title).toolbarTitleDisplayMode(.inline).toolbar {
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }.sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .topBarLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        head(26)
                        if let subtitle { Text(subtitle).font(.ui(13, .medium)).foregroundStyle(p.soft).oneLine() }
                    }
                    .fixedSize().padding(.leading, 6)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { bottom = $0 }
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

extension EnvironmentValues {
    @Entry var barBottom: CGFloat = 0
}

struct TopInset: ViewModifier {
    var on: Bool
    var rest: CGFloat = 0
    var lift: CGFloat = 28
    @State private var scrolled = false
    @State private var top: CGFloat = 0
    @Environment(\.barBottom) private var barBottom

    private var raise: CGFloat { barBottom > 0 && top > 0 ? min(lift, max(0, top - barBottom)) : lift }

    func body(content: Content) -> some View {
        content.contentMargins(.top, on ? -raise : rest, for: .scrollContent)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top = $0 }
            .scrollEdgeEffectStyle(.soft, for: .top)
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
    var edge = Edge.bottom
    @State private var router = Router.shared
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack {
            if let t = router.toast {
                ToastPill(toast: t, edge: edge)
                    .transition(reduced ? .opacity : (edge == .top ? AnyTransition.offset(y: -16) : .move(edge: edge)).combined(with: .opacity).combined(with: .scale(scale: 0.9)))
                    .id(t.id)
                    .task(id: t.id) {
                        try? await Task.sleep(for: .seconds(t.undo == nil ? 3 : 5))
                        if !Task.isCancelled { withAnimation(.snappy) { router.toast = nil } }
                    }
            }
        }
    }
}

private struct ToastPill: View {
    var toast: Toast
    var edge: Edge
    @State private var drag: CGFloat = 0
    @Environment(\.palette) private var p
    @Environment(\.dynamicTypeSize) private var type

    private var size: CGFloat { type > .large ? 17 : 15 }
    private static let named = /(.+)( (?:taken|skipped|cleared|added|saved|archived|deleted|is back)\b.*)/

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                if let m = toast.text.wholeMatch(of: Self.named) {
                    Text(m.1).lineLimit(1)
                    Text(m.2).lineLimit(1).fixedSize()
                } else { Text(toast.text).lineLimit(1) }
            }
            .font(.custom("Rethink Sans", fixedSize: size).weight(.semibold)).accessibilityElement(children: .combine)
            if let undo = toast.undo {
                Button {
                    withAnimation(.smooth) { undo(); Router.shared.toast = nil }
                    Router.shared.tick()
                    Feels.tap()
                } label: {
                    Text("Undo").font(.custom("Gabarito", fixedSize: size).weight(.bold)).foregroundStyle(p.pipInk).oneLine()
                        .padding(.horizontal, 14).frame(height: 36).background(p.pipWash, in: .capsule).frame(minHeight: 44)
                }
                .buttonStyle(Pressable()).padding(.leading, 4)
            }
        }
        .foregroundStyle(p.ink)
        .padding(.leading, 20).padding(.trailing, toast.undo == nil ? 20 : 8).frame(minHeight: 52)
        .glassEffect(.regular.tint(p.card.opacity(0.82)), in: .capsule)
        .shadow(color: .black.opacity(0.1), radius: 14, y: 5)
        .frame(maxWidth: 480).padding(.horizontal, 16)
        .offset(y: drag)
        .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { g in
            let y = edge == .bottom ? g.translation.height : -g.translation.height
            drag = (y > 0 ? y : y / 6) * (edge == .bottom ? 1 : -1)
        }.onEnded { g in
            let y = edge == .bottom ? g.predictedEndTranslation.height : -g.predictedEndTranslation.height
            withAnimation(.snappy) { if y > 40 { Router.shared.toast = nil } else { drag = 0 } }
        })
    }
}

@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
