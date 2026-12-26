import PhotosUI
import SwiftUI
import Vision

enum EditStep: Hashable { case schedule, review }

struct Editor: View {
    var prev: Medicine?
    @State private var d: Draft
    @State private var path: [EditStep] = []
    @State private var times: [RoutineId: String] = [:]
    @State private var tried = false
    @State private var leaving = false
    @State private var store = Store.shared
    @State private var typing = false
    @Environment(\.roomy) private var roomy
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    private let first: Draft

    init(_ med: Medicine?) {
        prev = med
        first = med.map(Draft.init) ?? Draft()
        _d = State(initialValue: first)
    }

    private var routines: [Routine] {
        RoutineId.allCases.map { id in
            var r = store.settings.routine(id)
            if d.scheduled, d.routines.contains(id), let t = times[id] { r.weekday = t }
            return r
        }
    }

    private var changed: [Routine] { routines.filter { $0.weekday != store.settings.routine($0.id).weekday } }

    var body: some View {
        NavigationStack(path: $path) {
            page("What do you take?", 0, d.detailsProblem) { MedicineFields(d: $d, isNew: prev == nil) }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") { if d == first { dismiss() } else { leaving = true } }
                            .confirmationDialog("Leave without saving?", isPresented: $leaving, titleVisibility: .visible) { Button("Discard changes", role: .destructive) { dismiss() } }
                    }
                }
                .navigationDestination(for: EditStep.self) { step in
                    switch step {
                    case .schedule: page("When do you use it?", 1, d.problem) { ScheduleFields(d: $d, routines: routines, times: $times) }
                    case .review: page("Does this look right?", 2, d.problem) { ReviewFields(d: $d, routines: routines, changed: changed, path: $path) }
                    }
                }
        }
        .interactiveDismissDisabled(d != first)
        .frame(idealWidth: roomy ? 620 : nil, idealHeight: roomy ? 840 : nil)
        .presentationDetents([.large]).presentationSizing(.fitted).presentationBackground(p.milk)
        .modifier(Themed())
    }

    private func page(_ title: String, _ step: Int, _ problem: String?, @ViewBuilder _ fields: () -> some View) -> some View {
        Form { Group { fields() }.listRowBackground(p.card) }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in typing = true }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in typing = false }
            .scrollContentBackground(.hidden).background(p.milk)
            .modifier(ListSides()).contentMargins(.top, 8, for: .scrollContent)
            .scrollDismissesKeyboard(.interactively).scrollEdgeEffectStyle(.hard, for: .bottom)
            .navigationTitle(title).navigationSubtitle("Step \(step + 1) of 3").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done", systemImage: "checkmark") { hideKeyboard() }
                }
            }
            .safeAreaBar(edge: .bottom) {
                VStack(spacing: 8) {
                    if tried, let problem { Text(problem).font(.ui(15, .semibold)).foregroundStyle(p.danger).oneLine().transition(.opacity) }
                    Primary(step == 0 ? "Schedule" : step == 1 ? "Review" : prev == nil ? "Add medicine" : "Save changes", icon: step == 2 ? "checkmark" : nil) { next(step, problem) }.frame(maxWidth: roomy ? 340 : .infinity)
                }
                .padding(.horizontal, 20).padding(.bottom, roomy ? 20 : 8).column()
                .opacity(typing ? 0 : 1).allowsHitTesting(!typing).accessibilityHidden(typing)
            }
            .animation(.smooth(duration: 0.25), value: typing)
    }

    private func next(_ step: Int, _ problem: String?) {
        hideKeyboard()
        if let problem {
            withAnimation { tried = true }
            Feels.warn()
            AccessibilityNotification.Announcement(problem).post()
            return
        }
        tried = false
        if step < 2 {
            path = step == 0 ? [.schedule] : [.schedule, .review]
            return Feels.tick()
        }
        save()
    }

    private func save() {
        let med = d.medicine(prev)
        let before = store.routines
        let moved = changed
        let (book, undo) = putMed(store.state.book, med)
        let next = routines
        store.update { s in
            s.meds = book.meds
            if !moved.isEmpty { s.settings.routines = next }
        }
        Router.shared.tick()
        Feels.success()
        Feels.sound(.taken)
        Router.shared.say("\(med.name) \(prev == nil ? "added" : "saved")") { [store] in
            store.edit(undo)
            if !moved.isEmpty { store.settings { $0.routines = before } }
        }
        dismiss()
    }
}

private struct Named<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content
    @Environment(\.palette) private var p

    init(_ title: String, @ViewBuilder content: () -> Content) { (self.title, self.content) = (title, content()) }

    var body: some View {
        Section { content } header: { Text(title).font(.display(16, .bold)).foregroundStyle(p.soft).textCase(nil) }
    }
}

private struct NumberField: View {
    var title: String
    var unit: String
    @Binding var value: Double
    var whole = false
    @State private var text = ""
    @Environment(\.palette) private var p

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                TextField("0", text: $text).keyboardType(whole ? .numberPad : .decimalPad).multilineTextAlignment(.trailing).font(.ui(17, .bold)).frame(minWidth: 40)
                    .accessibilityLabel(title)
                Text(unit).foregroundStyle(p.soft).oneLine().fixedSize()
            }
        } label: { Text(title).oneLine() }
        .onAppear { text = value > 0 ? plainNum(value) : "" }
        .onChange(of: text) { value = Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0 }
        .onChange(of: value) { if (Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0) != value { text = value > 0 ? plainNum(value) : "" } }
    }
}

private struct MedicineFields: View {
    @Binding var d: Draft
    var isNew: Bool
    @State private var more = false
    @State private var line = ""
    @State private var reading = false
    @State private var photo: PhotosPickerItem?
    @State private var picking = false
    @State private var camera = false
    @Environment(\.palette) private var p

    var body: some View {
        let f = d.form.fields
        Section {
            HStack(spacing: 12) {
                Pill(look: Look(shape: d.shape, colors: d.colors), form: d.form, size: 28).frame(width: 40, height: 40).background(p.milk, in: .rect(cornerRadius: 13))
                TextField("Name on the label", text: $d.name).font(.display(20, .bold)).textInputAutocapitalization(.words).autocorrectionDisabled().submitLabel(.done)
                    .accessibilityLabel("Medicine name")
            }
            let past = suggestions
            if !past.isEmpty {
                ScrollView(.horizontal) {
                    HStack { ForEach(past, id: \.self) { n in Button(n) { d.name = n }.buttonStyle(.bordered).tint(p.pipInk).font(.ui(14, .semibold)) } }
                }
                .scrollIndicators(.hidden)
            }
        }
        if isNew { shorthand }
        Named("Type") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(MedicineType.allCases) { type($0) }
            }
            .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
        }
        Named("Dose") {
            if d.insulin {
                Text("You set the units on the next step.").font(.ui(15)).foregroundStyle(p.pipInk)
            } else if d.form == .cream {
                TextField("Thin layer, or fingertip units", text: $d.instructions).accessibilityLabel(f.amount)
            } else {
                NumberField(title: f.amount, unit: d.doseUnit?.rawValue ?? (d.amount == 1 ? d.form.nouns.one : f.noun), value: $d.amount, whole: d.form.wholeOnly)
                if d.form == .injection {
                    Picker("Dose unit", selection: $d.doseUnit) {
                        Text("injections").tag(DoseUnit?.none)
                        ForEach([DoseUnit.ml, .mg, .mcg, .units], id: \.self) { Text($0.rawValue).tag(Optional($0)) }
                    }
                }
            }
            if let site = f.site { TextField("\(site): \(f.siteExample.lowercased())", text: $d.site).accessibilityLabel(site) }
        }
        Section {
            DisclosureGroup(isExpanded: $more) {
                LabeledContent(d.insulin ? "Concentration" : "Strength") {
                    TextField(d.insulin ? "100 units / ml" : f.strength, text: Binding(
                        get: { !d.strengthLabel.isEmpty ? d.strengthLabel : Double(d.strength).map { fmtStrength(Strength(value: $0, unit: d.unit)) } ?? "" },
                        set: { d.strengthLabel = $0; d.strength = "" }
                    )).multilineTextAlignment(.trailing)
                }
                TextField("Anything you want to remember", text: $d.notes, axis: .vertical).lineLimit(2...5).accessibilityLabel("Notes")
            } label: { SettingLine(title: d.insulin ? "Concentration & notes" : "Strength & notes", hint: "Optional, from the label", icon: "text.alignleft") }
        }
        .onAppear { more = !d.strength.isEmpty || !d.strengthLabel.isEmpty || !d.notes.isEmpty }
    }

    private var suggestions: [String] {
        let q = d.name.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return [] }
        return Array(Set(Store.shared.meds.map(\.name))).filter { $0.lowercased().contains(q) && $0.lowercased() != q }.sorted().prefix(4).map { $0 }
    }

    private func type(_ t: MedicineType) -> some View {
        let on = d.type == t
        let tint = on ? "#17a58f" : "#8fc6e8"
        return Button {
            Feels.tick()
            withAnimation(.snappy) { d.select(t) }
        } label: {
            VStack(spacing: 5) {
                Pill(look: Look(shape: t.form == .capsule ? .cap : .round, colors: t.form == .capsule ? [tint, "#f6d57a"] : [tint]), form: t.form, size: 28)
                Text(t.rawValue).font(.ui(13, .semibold)).foregroundStyle(on ? p.pipInk : p.ink).oneLine()
            }
            .padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 70)
            .background(on ? p.pipWash : p.milk, in: .rect(cornerRadius: 16))
            .overlay { if on { RoundedRectangle(cornerRadius: 16).strokeBorder(p.pip, lineWidth: 2) } }
        }
        .buttonStyle(Pressable()).accessibilityAddTraits(on ? .isSelected : [])
    }

    private var shorthand: some View {
        let parsed = parse(line)
        return Section {
            HStack {
                TextField("Metformin 500mg 1-0-1", text: $line).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.done)
                    .onSubmit { if parsed.understood { use(parsed) } }.accessibilityLabel("Prescription shorthand")
                if reading { ProgressView() } else {
                    Menu {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) { Button("Take a photo", systemImage: "camera") { camera = true } }
                        Button("Choose a photo", systemImage: "photo") { picking = true }
                    } label: { Image(systemName: "text.viewfinder").font(.system(size: 20, weight: .medium)).foregroundStyle(p.pipInk).frame(width: 44, height: 36) }
                        .accessibilityLabel("Scan a label")
                }
            }
            if !line.isEmpty {
                Text(echo(parsed).joined(separator: " · ")).font(.ui(14)).foregroundStyle(p.soft)
                Button("Use these details") { use(parsed) }.font(.display(16, .bold)).foregroundStyle(p.pipInk).disabled(!parsed.understood)
            }
        } header: {
            Text("Or as the prescription says it").font(.display(16, .bold)).foregroundStyle(p.soft).textCase(nil).oneLine()
        }
        .photosPicker(isPresented: $picking, selection: $photo, matching: .images)
        .onChange(of: photo) {
            guard let item = photo else { return }
            photo = nil
            Task { await read(try? await item.loadTransferable(type: Data.self)) }
        }
        .fullScreenCover(isPresented: $camera) { CameraPicker { data in Task { await read(data) } }.ignoresSafeArea() }
    }

    private func use(_ parsed: Parsed) {
        withAnimation(.snappy) { d.apply(parsed) }
        line = ""
        Feels.success()
    }

    private func read(_ data: Data?) async {
        guard let data else { return }
        reading = true
        defer { reading = false }
        let request = RecognizeTextRequest()
        let found = try? await request.perform(on: data)
        line = shorthandFromScan((found ?? []).compactMap { $0.topCandidates(1).first?.string })
        if line.isEmpty { Router.shared.say("Couldn’t read that label") } else { Feels.success() }
    }
}

private struct CameraPicker: UIViewControllerRepresentable {
    var done: (Data?) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController()
        c.sourceType = .camera
        c.delegate = context.coordinator
        return c
    }

    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Delegate { Delegate(self) }

    final class Delegate: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ p: CameraPicker) { parent = p }

        func imagePickerController(_ c: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.done((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9))
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ c: UIImagePickerController) { parent.dismiss() }
    }
}

private func reminderTimes(_ a: Anchor, _ routines: [Routine]) -> String {
    guard let id = a.routine, let r = routines.first(where: { $0.id == id }) else { return a.offset == nil ? (anchorText(a).replacingOccurrences(of: "at ", with: "")) : "" }
    func t(_ v: String) -> String { fmtTime(fromMin(((toMin(v) + (a.offset ?? 0)) % 1440 + 1440) % 1440)) }
    if let w = r.weekend, w != r.weekday { return "\(t(r.weekday)), \(t(w)) weekends" }
    return t(r.weekday)
}

private struct ScheduleFields: View {
    @Binding var d: Draft
    var routines: [Routine]
    @Binding var times: [RoutineId: String]
    @Environment(\.palette) private var p

    private var mealPlan: Bool { d.insulin && d.scheduled && d.variable && d.food == .before && d.times.isEmpty && d.routines.allSatisfy(\.isMeal) }
    private var unit: String { d.insulin ? "units" : d.doseUnit?.rawValue ?? d.form.fields.noun }

    private func count(_ title: String, _ value: Binding<Int>, _ range: ClosedRange<Int>, step: Int = 1, _ text: String) -> some View {
        Stepper(value: value, in: range, step: step) {
            HStack {
                Text(title).oneLine()
                Spacer(minLength: 6)
                Text(text).fontWeight(.bold).monospacedDigit().oneLine().contentTransition(.numericText())
            }
        }
    }

    var body: some View {
        if d.insulin {
            Named("How is it scheduled?") {
                Picker("Insulin schedule", selection: Binding(get: { mealPlan }, set: { d.useInsulin(bedtime: !$0) })) {
                    Text("Meal times").tag(true)
                    Text("Set times").tag(false)
                }
                .pickerStyle(.segmented).labelsHidden()
            }
        }
        repeats
        if d.scheduled { reminders }
        if d.insulin, !d.variable || !d.scheduled { Section { NumberField(title: "Units per dose", unit: "units", value: $d.amount) } }
        if d.scheduled {
            timing
            Section {
                Toggle(isOn: $d.course.animation()) { SettingLine(title: "End after some days", hint: d.course ? "The course ends on its own" : "Optional, for a course", icon: "flag") }.tint(p.pipDeep)
                if d.course {
                    count("Length", $d.courseDays, 1...365, plural(d.courseDays, "day"))
                    DatePicker("Starting", selection: $d.start.asDay, displayedComponents: .date)
                }
            }
        }
    }

    private var repeats: some View {
        Section {
            Picker(selection: Binding(get: { d.kind }, set: { k in withAnimation { d.kind = k; if k == .once || k == .prn { d.variable = false } } })) {
                Text("Every day").tag(Schedule.Kind.daily)
                Text("Some days").tag(Schedule.Kind.weekdays)
                Text("Every few days").tag(Schedule.Kind.interval)
                Text("When needed").tag(Schedule.Kind.prn)
                Text("Once").tag(Schedule.Kind.once)
                Text("On and off").tag(Schedule.Kind.cycle)
            } label: { Text(d.form == .patch ? "Change it" : "Repeat") }
            switch d.kind {
            case .daily: EmptyView()
            case .weekdays:
                HStack(spacing: 4) {
                    ForEach([1, 2, 3, 4, 5, 6, 0], id: \.self) { i in
                        let on = d.days.contains(i)
                        let key = addDays("2026-10-18", i)
                        Button(fmtDay(key, "EEEEE")) {
                            Feels.tick()
                            if on { d.days.removeAll { $0 == i } } else { d.days.append(i) }
                        }
                        .font(.display(15, .bold)).foregroundStyle(on ? p.onPip : p.ink).frame(maxWidth: .infinity, minHeight: 44).background(on ? p.pipDeep : p.milk, in: .rect(cornerRadius: 13))
                        .buttonStyle(.plain).accessibilityLabel(fmtDay(key, "EEEE")).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            case .interval:
                count("Every", $d.everyDays, 2...365, "\(d.everyDays) days")
                DatePicker("Starting", selection: $d.start.asDay, displayedComponents: .date)
            case .cycle:
                count("Days on", $d.on, 1...365, "\(d.on)")
                count("Days off", $d.off, 1...365, "\(d.off)")
                DatePicker("Starting", selection: $d.start.asDay, displayedComponents: .date)
            case .once:
                DatePicker("Date", selection: Binding(get: { dueDay(d.once) }, set: { d.once = dueKey($0, dueTime(d.once)) }).asDay, displayedComponents: .date)
                DatePicker("Time", selection: Binding(get: { dueTime(d.once) }, set: { d.once = dueKey(dueDay(d.once), $0) }).asTime, displayedComponents: .hourAndMinute)
            case .prn:
                Toggle("Minimum gap", isOn: $d.limitGap.animation()).tint(p.pipDeep)
                if d.limitGap { NumberField(title: "Hours between doses", unit: "h", value: $d.gap) }
                Toggle("Daily limit", isOn: $d.limitMax.animation()).tint(p.pipDeep)
                if d.limitMax { NumberField(title: "Doses in a day", unit: "a day", value: Binding(get: { Double(d.max) }, set: { d.max = Int($0) }), whole: true) }
            }
        } footer: {
            if d.kind == .prn { Text("No reminders. Log a dose whenever you use it, and add limits only if they were prescribed.").font(.ui(13)) }
        }
    }

    private var reminders: some View {
        Section {
            ForEach(RoutineId.allCases.filter { !mealPlan || $0.isMeal }) { r in
                let on = d.routines.contains(r)
                Toggle(isOn: Binding(get: { on }, set: { v in withAnimation { if v { d.routines.append(r) } else { d.routines.removeAll { $0 == r } } } })) {
                    HStack(spacing: 12) {
                        SceneIcon(scene: r.scene)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(r.name).font(.ui(17, .medium)).oneLine()
                            Text(on ? "Reminds at \(reminderTimes(.routine(r, offsetMin: d.offset(r)), routines))" : fmtTime(routines.first { $0.id == r }!.weekday)).font(.ui(13)).foregroundStyle(p.soft).oneLine()
                        }
                    }
                }
                .tint(p.pipDeep)
                if on {
                    DatePicker(selection: Binding(get: { routines.first { $0.id == r }!.weekday }, set: { times[r] = $0 }).asTime, displayedComponents: .hourAndMinute) {
                        Text(r == .wake ? "You wake at" : r == .bed ? "You sleep at" : "You eat at").foregroundStyle(p.soft).oneLine().padding(.leading, 38)
                    }
                    if d.variable { dose(r.rawValue) }
                }
            }
            if !mealPlan {
                ForEach($d.times) { $t in
                    HStack {
                        Button("Remove this time", systemImage: "minus.circle.fill") { withAnimation { d.times.removeAll { $0.id == t.id } } }.labelStyle(.iconOnly).foregroundStyle(p.danger).buttonStyle(.plain).frame(width: 30, height: 44)
                        DatePicker("Clock time", selection: $t.t.asTime, displayedComponents: .hourAndMinute)
                    }
                    if d.variable { dose("time-\(t.id)") }
                }
                Button("Add a clock time", systemImage: "plus") {
                    withAnimation { d.times.append(ClockTime(id: Int(Date.now.timeIntervalSince1970 * 1000), t: "09:00")) }
                }
                .foregroundStyle(p.pipInk).font(.ui(17, .semibold))
                if d.form != .cream, d.variable || d.anchors.count > 1 {
                    Toggle("Different amount each time", isOn: Binding(get: { d.variable }, set: { v in
                        withAnimation {
                            for key in d.routines.map(\.rawValue) + d.times.map({ "time-\($0.id)" }) where d.amounts[key] == nil { d.amounts[key] = d.amount > 0 ? plainNum(d.amount) : "" }
                            d.variable = v
                        }
                    })).tint(p.pipDeep).oneLine()
                }
            }
        } header: { Text("Reminders").font(.display(16, .bold)).foregroundStyle(p.soft).textCase(nil) } footer: {
            Text("Meal and sleep times are shared by all your medicines.").font(.ui(13))
        }
    }

    private func dose(_ key: String) -> some View {
        LabeledContent {
            HStack(spacing: 6) {
                TextField("0", text: Binding(get: { d.amounts[key] ?? "" }, set: { d.amounts[key] = $0.replacingOccurrences(of: ",", with: ".") }))
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(.ui(17, .bold)).accessibilityLabel("Dose")
                Text(unit).foregroundStyle(p.soft).fixedSize()
            }
        } label: { Text("Dose").foregroundStyle(p.soft).padding(.leading, 38) }
    }

    @ViewBuilder private var timing: some View {
        let meals = d.routines.contains(where: \.isMeal)
        if d.form.hasFoodTiming || (mealPlan || d.before && meals) {
            Section {
                if d.form.hasFoodTiming {
                    Picker("Food", selection: Binding(get: { d.food }, set: { f in withAnimation { d.food = f; d.before = f == .before; d.offsets = [:] } })) {
                        Text("Any time").tag(Food?.none)
                        ForEach(Food.allCases, id: \.self) { Text($0 == .empty ? "Empty stomach" : $0.text.capitalizedFirst).tag(Optional($0)) }
                    }
                }
                if mealPlan || d.before && meals {
                    count("Remind me", Binding(get: { d.beforeMin }, set: { d.beforeMin = $0; d.offsets = [:] }), 0...120, step: 5, d.beforeMin == 0 ? "at the meal" : "\(d.beforeMin) min before")
                }
            }
        }
    }
}

private struct ReviewFields: View {
    @Binding var d: Draft
    var routines: [Routine]
    var changed: [Routine]
    @Binding var path: [EditStep]
    @State private var half = 0
    @Environment(\.palette) private var p

    var body: some View {
        let med = d.medicine()
        Section {
            Button { path = [] } label: {
                HStack(spacing: 14) {
                    PillChip(med, size: 56)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(med.name).font(.display(22)).oneLine(0.6)
                        Text(doseLine(med)).font(.ui(15)).foregroundStyle(p.soft).oneLine()
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "pencil").foregroundStyle(p.soft)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityHint("Edits the medicine")
        }
        Section {
            Button { path = [.schedule] } label: {
                HStack {
                    Text(scheduleParts(med.schedule).days).font(.ui(17, .semibold)).oneLine()
                    Spacer(minLength: 0)
                    Image(systemName: "pencil").foregroundStyle(p.soft)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityHint("Edits the schedule")
            ForEach(med.schedule.anchors ?? [], id: \.self) { a in
                HStack {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(anchorText(a).capitalizedFirst).oneLine()
                        if a.routine != nil { Text(reminderTimes(a, routines)).font(.ui(14)).foregroundStyle(p.soft).oneLine() }
                    }
                    Spacer(minLength: 8)
                    Text(medicineDose(med, a.amount ?? med.amount)).fontWeight(.bold).oneLine()
                }
            }
            if d.course, d.scheduled { Text("For \(plural(d.courseDays, "day")), from \(fmtDay(d.start, "d MMM"))").foregroundStyle(p.soft).oneLine() }
        } footer: {
            VStack(alignment: .leading) {
                ForEach(changed, id: \.id) { r in
                    let others = Store.shared.meds.active.filter { $0.schedule.anchors?.contains { $0.routine == r.id } == true }.count
                    Text("Saving sets \(r.id.name.lowercased()) to \(fmtTime(r.weekday))\(others > 0 ? ", which moves \(plural(others, "other medicine"))" : "").").font(.ui(13))
                }
            }
        }
        if let unit = stockUnit {
            Section {
                Toggle(isOn: $d.stock.animation()) { SettingLine(title: "Track what’s left", hint: "Counts down in \(unit)", icon: "shippingbox") }.tint(p.pipDeep)
                if d.stock {
                    NumberField(title: "Left now", unit: unit, value: $d.count)
                    Stepper(value: $d.refill, in: 1...60) { HStack { Text("Remind with").oneLine(); Spacer(); Text("\(plural(d.refill, "day")) left").fontWeight(.bold).oneLine() } }
                    NumberField(title: "A refill adds", unit: unit, value: $d.pack)
                }
            }
        }
        if d.form == .tablet || d.form == .capsule { appearance }
    }

    private var stockUnit: String? {
        d.insulin ? "units" : d.form == .injection ? d.doseUnit?.rawValue ?? "injections" : d.form.fields.stock ?? (d.stock ? "doses" : nil)
    }

    private var appearance: some View {
        Section {
            if d.form == .tablet {
                Picker("Shape", selection: $d.shape) {
                    Text("Round").tag(PillShape.round)
                    Text("Oval").tag(PillShape.oval)
                }
            } else {
                Picker("Half", selection: $half) {
                    Text("Left half").tag(0)
                    Text("Right half").tag(1)
                }
                .pickerStyle(.segmented).labelsHidden()
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 4) {
                ForEach(pillColors, id: \.css) { c in
                    let i = d.form == .capsule ? half : 0
                    let on = d.colors.indices.contains(i) && d.colors[i] == c.css
                    Button {
                        Feels.tick()
                        if d.form == .capsule {
                            if d.colors.count < 2 { d.colors = [d.colors.first ?? c.css, c.css] }
                            d.colors[i] = c.css
                        } else { d.colors = [c.css] }
                    } label: {
                        Circle().fill(Color(css: c.css)).overlay { Circle().strokeBorder(p.lineStrong, lineWidth: 1) }.padding(on ? 5 : 2)
                            .overlay { if on { Circle().strokeBorder(p.pip, lineWidth: 2.5) } }.frame(width: 38, height: 38).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityLabel(c.name).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        } header: { Text("How it looks").font(.display(16, .bold)).foregroundStyle(p.soft).textCase(nil) }
    }
}
