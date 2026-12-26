import SwiftUI

struct MedicinesView: View {
    @State private var router = Router.shared
    @State private var store = Store.shared
    @State private var width: CGFloat = 390
    @State private var archived = false
    @Environment(\.palette) private var p

    private var wide: Bool { width > 860 }

    var body: some View {
        NavigationStack(path: wide ? .constant([]) : $router.medicines) {
            HStack(spacing: 0) {
                list
                if wide, let id = router.medicines.last ?? store.meds.active.first?.id {
                    MedicineDetail(id: id, beside: true).id(id).frame(width: width * 0.54).transition(.opacity)
                }
            }
            .background(p.milk)
            .page("Medicines")
            .toolbar {
                ToolbarSpacer(.fixed)
                ToolbarItem(placement: .primaryAction) { Button("Add medicine", systemImage: "plus") { router.show(.add) } }
            }
            .navigationDestination(for: String.self) { MedicineDetail(id: $0) }
        }
        .background(p.milk)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    @ViewBuilder private var list: some View {
        let active = store.meds.active
        let old = store.meds.filter(\.isArchived)
        List {
            if active.isEmpty {
                VStack(spacing: 10) {
                    Pip(.idle, size: 112, poke: true)
                    Text("No medicines yet").font(.display(22)).oneLine()
                    Text("Add one and it shows up on Today at the right time.").foregroundStyle(p.soft).multilineTextAlignment(.center)
                    Primary("Add a medicine", icon: "plus", wide: false) { router.show(.add) }.padding(.top, 6)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 32).listRowBackground(p.card)
            } else {
                Section { ForEach(active) { row($0) } }
            }
            if !old.isEmpty {
                Section(isExpanded: $archived) { ForEach(old) { row($0).opacity(0.7) } } header: {
                    Text("Archived · \(old.count)").font(.display(16, .bold)).foregroundStyle(p.soft)
                }
            }
        }
        .listStyle(.sidebar).modifier(TopInset(on: wide, rest: 8))
        .scrollContentBackground(.hidden).background(p.milk)
    }

    private func row(_ med: Medicine) -> some View {
        let today = dayKey(router.now)
        let info = stockInfo(med, store.routines, today)
        let c = courseDay(med, today)
        let on = wide && (router.medicines.last ?? store.meds.active.first?.id) == med.id
        return Button { router.medicines = [med.id] } label: {
            HStack(spacing: 12) {
                PillChip(med, size: 48)
                VStack(alignment: .leading, spacing: 1) {
                    Text(med.name).font(.display(17, .bold)).oneLine()
                    Text(doseLine(med, food: false)).font(.ui(14)).foregroundStyle(p.soft).oneLine()
                    Text(shortSchedule(med.schedule) + (c?.total.map { " · day \(c!.n) of \($0)" } ?? "")).font(.ui(13)).foregroundStyle(p.soft).oneLine()
                }
                Spacer(minLength: 0)
                if let info {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(fmtNum(info.count)) left").font(.ui(14, info.low ? .bold : .regular)).foregroundStyle(info.low ? p.ink : p.soft).oneLine()
                        if info.low { Text("refill soon").font(.ui(12, .semibold)).foregroundStyle(p.soft).oneLine() }
                    }
                    .layoutPriority(1)
                }
                if !wide { Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(p.soft) }
            }
            .padding(.vertical, 6).contentShape(.rect).foregroundStyle(p.ink)
        }
        .buttonStyle(.plain)
        .listRowBackground(on ? p.pipWash : p.card)
        .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 14))
        .swipeActions(edge: .trailing) {
            Button(med.isArchived ? "Bring back" : "Archive", systemImage: "archivebox") { MedicineActions.archive(med) }.tint(p.dusk)
            Button("Edit", systemImage: "pencil") { router.panel = .edit(med.id) }.tint(p.pipDeep)
        }
        .contextMenu { MedicineActions.menu(med) }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
}

@MainActor
enum MedicineActions {
    static func archive(_ med: Medicine) {
        var m = med
        m.archived = med.isArchived ? nil : true
        change(putMed(Store.shared.state.book, m), med.isArchived ? "\(med.name) is back" : "\(med.name) archived")
    }

    static func delete(_ med: Medicine) {
        Router.shared.medicines = []
        change(deleteMed(Store.shared.state.book, med.id), "\(med.name) deleted")
    }

    private static func change(_ edit: (Book, Edit), _ text: String) {
        Router.shared.act(Outcome(book: edit.0, undo: edit.1, message: text, feel: .quiet))
    }

    @ViewBuilder static func menu(_ med: Medicine, delete ask: (() -> Void)? = nil) -> some View {
        Button("Edit", systemImage: "pencil") { Router.shared.panel = .edit(med.id) }
        Button(med.isArchived ? "Bring back" : "Archive", systemImage: "archivebox") { archive(med) }
        Button("Delete", systemImage: "trash", role: .destructive) { ask?() ?? delete(med) }
    }
}

struct MedicineDetail: View {
    var id: String
    var beside = false
    @State private var router = Router.shared
    @State private var store = Store.shared
    @State private var asking = false
    @Environment(\.palette) private var p

    var body: some View {
        ScrollView {
            if let med = store.meds.find(id) { page(med) } else {
                VStack(spacing: 12) {
                    Pip(.lost, size: 128)
                    Text("That medicine isn’t here").font(.display(24)).oneLine()
                }
                .frame(maxWidth: .infinity).padding(.top, 80)
            }
        }
        .background(p.milk)
        .modifier(InlineTitle(on: !beside))
    }

    private func page(_ med: Medicine) -> some View {
        let today = dayKey(router.now)
        let info = stockInfo(med, store.routines, today)
        let c = courseDay(med, today)
        return VStack(spacing: 14) {
            Card(padding: 18) {
                HStack(spacing: 14) {
                    PillChip(med, size: 76)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(med.name).font(.display(28, relativeTo: .title)).oneLine(0.6).accessibilityAddTraits(.isHeader)
                        Text(doseLine(med)).font(.ui(15)).foregroundStyle(p.soft).oneLine()
                    }
                }
                schedule(med)
                if let c, let total = c.total {
                    Text("Course: day \(min(max(c.n, 1), total)) of \(total)\(c.end.map { ", ends \(relDay($0, today))" } ?? "")").font(.ui(15)).foregroundStyle(p.soft).oneLine()
                }
                if med.isArchived { Text("Archived. It won’t remind you.").font(.ui(15, .semibold)).foregroundStyle(p.soft) }
            }
            if let info {
                Card {
                    HStack(spacing: 12) {
                        if info.low { Pip(.low, size: 46) }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(fmtNum(info.count)) left").font(.display(18, .bold)).oneLine()
                            Text((info.days.map { "About \(plural($0, "day"))" } ?? "Only when needed") + (info.low ? " · refill soon" : "")).font(.ui(15)).foregroundStyle(p.soft).oneLine()
                        }
                        Spacer(minLength: 0)
                        RefillButton(med: med)
                    }
                }
            }
            recent(med, today)
            if let notes = med.notes {
                Card {
                    Text("Notes").font(.display(18, .bold))
                    Text(notes).foregroundStyle(p.soft)
                }
            }
        }
        .padding(16).column(720)
        .toolbar {
            ToolbarItem { Button("Edit", systemImage: "pencil") { router.panel = .edit(med.id) } }
            ToolbarItem { Menu("More options", systemImage: "ellipsis") { MedicineActions.menu(med) { asking = true } } }
        }
        .confirmationDialog("Delete \(med.name) and its history?", isPresented: $asking, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { MedicineActions.delete(med) }
        }
    }

    @ViewBuilder private func schedule(_ med: Medicine) -> some View {
        let at = med.schedule.anchors ?? []
        if at.contains(where: { $0.amount != nil }) {
            Text(shortSchedule(med.schedule)).font(.ui(16, .semibold)).oneLine()
            VStack(spacing: 6) {
                ForEach(at, id: \.self) { a in
                    HStack {
                        Text(anchorText(a).capitalizedFirst).oneLine()
                        Spacer(minLength: 8)
                        Text(medicineDose(med, a.amount ?? med.amount)).fontWeight(.bold).oneLine()
                    }
                    .font(.ui(15)).padding(.horizontal, 12).padding(.vertical, 9).background(p.milk, in: .rect(cornerRadius: 14))
                }
            }
        } else {
            let parts = scheduleParts(med.schedule)
            VStack(alignment: .leading, spacing: 1) {
                Text(parts.days).font(.ui(16, .semibold)).oneLine()
                if let t = parts.times { Text(t.capitalizedFirst).font(.ui(15)).foregroundStyle(p.soft).oneLine() }
            }
        }
    }

    private func recent(_ med: Medicine, _ today: String) -> some View {
        let period = Period.last(14, today: today)
        let all = entries([med], store.routines, store.logs, period, router.now)
        let t = Tally(all)
        let days = Dictionary(grouping: all.filter { $0.status != .ahead && !$0.prn }, by: \.day)
        return Card {
            HStack(alignment: .firstTextBaseline) {
                Text("Last two weeks").font(.display(18, .bold)).oneLine()
                Spacer()
                if let pc = t.percent { Text("\(pc)% taken").font(.ui(15)).foregroundStyle(p.soft).oneLine() }
            }
            HStack(spacing: 4) {
                ForEach(0..<14, id: \.self) { i in
                    let d = days[addDays(period.from, i)] ?? []
                    let f = d.isEmpty ? 0 : Double(d.filter { $0.status == .taken }.count) / Double(d.count)
                    RoundedRectangle(cornerRadius: 6).fill(p.pip.opacity(f)).background(d.isEmpty ? .clear : p.line, in: .rect(cornerRadius: 6))
                        .overlay { if d.isEmpty { RoundedRectangle(cornerRadius: 6).strokeBorder(p.line, lineWidth: 1.5) } }
                }
            }
            .frame(height: 34).accessibilityElement().accessibilityLabel(t.total == 0 ? "No doses due in the last two weeks" : "\(t.taken) of \(t.total) doses taken in the last two weeks")
            VStack(spacing: 8) {
                ForEach(all.filter { $0.status == .taken || $0.status == .skipped }.prefix(5)) { e in
                    HStack {
                        Text("\(relDay(e.day, today).capitalizedFirst), \(fmtTime(e.due))").foregroundStyle(p.soft).oneLine()
                        Spacer(minLength: 8)
                        Text(e.status == .taken ? "Taken \(e.at.map(fmtTime) ?? "")" : "Skipped").oneLine()
                    }
                    .font(.ui(15))
                }
            }
            Quiet("See every entry", wide: !beside, least: 180) { router.entries(of: med.id) }.frame(maxWidth: .infinity)
        }
    }
}

private struct InlineTitle: ViewModifier {
    var on: Bool
    func body(content: Content) -> some View {
        if on { content.navigationBarTitleDisplayMode(.inline) } else { content.modifier(TopInset(on: true, lift: 44)) }
    }
}
