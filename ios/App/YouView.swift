import SwiftUI
import UniformTypeIdentifiers

struct YouView: View {
    @State private var router = Router.shared
    @State private var store = Store.shared
    @State private var card = false
    @State private var saving = false
    @State private var restoring = false
    @Environment(\.palette) private var p
    @Environment(\.roomy) private var roomy

    private func bind<T>(_ key: WritableKeyPath<Settings, T>) -> Binding<T> {
        Binding(get: { store.settings[keyPath: key] }, set: { v in store.settings { $0[keyPath: key] = v } })
    }

    var body: some View {
        let s = store.settings
        NavigationStack(path: $router.you) {
            HStack(spacing: 0) {
                if roomy {
                    form { reminders(s) }
                    form { keeping }
                } else {
                    form { reminders(s); keeping }
                }
            }
            .background(p.milk)
            .page("You")
            .navigationDestination(for: String.self) { _ in MealTimes() }
        }
        .sheet(isPresented: $card) { DoctorCard() }
        .fileExporter(isPresented: $saving, document: BackupFile(), contentType: .json, defaultFilename: "tend-\(dayKey())") { r in
            if case .success = r { router.say("Backup saved") }
        }
        .restoring($restoring)
    }

    private func form(@ViewBuilder _ rows: () -> some View) -> some View {
        Form { Group { rows() }.listRowBackground(p.card) }
            .buttonStyle(.plain)
            .scrollContentBackground(.hidden).background(p.milk)
            .modifier(ListSides()).modifier(TopInset(on: roomy, rest: 8))
    }

    @ViewBuilder private func reminders(_ s: Settings) -> some View {
                    Section {
                        HStack(spacing: 10) {
                            Pip(router.allowed ? .done : .nudge, size: 52, poke: true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(router.allowed ? "Reminders are on" : "Reminders are off").font(.display(18, .bold)).oneLine(0.6)
                                Text(router.allowed ? "Again after 30 min if missed" : "Let Tend notify you").font(.ui(14)).foregroundStyle(p.soft).oneLine()
                            }
                            if !router.allowed {
                                Spacer(minLength: 0)
                                Primary("Turn on", wide: false) { Task { await router.askPermission() } }.layoutPriority(1).accessibilityLabel("Turn on reminders").transition(.scale(scale: 0.9).combined(with: .opacity))
                            }
                        }
                        .animation(.smooth(duration: 0.3), value: router.allowed)
                        toggle("Names in reminders", s.hideNames ? "Only the time shows" : "Each medicine by name", .icLock, Binding(get: { !s.hideNames }, set: { v in store.settings { $0.hideNames = !v } }))
                        toggle("Refill reminders", s.refillAlerts ? "When a supply runs low" : "Shown on Today only", .icBox, bind(\.refillAlerts))
                        Button { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) } } label: { line("Sounds and banners", "In Settings", .icBell, chevron: true) }
                    }
                    Section {
                        NameRow()
                        NavigationLink(value: "meals") { line("Meal & sleep times", "When you wake, eat, sleep", .icMeals) }
                        TravelRows()
                    } header: { header("Your day") }
                    Section {
                        Picker(selection: bind(\.theme)) {
                            Text("System").tag(Theme.system)
                            Text("Light").tag(Theme.light)
                            Text("Night").tag(Theme.dark)
                        } label: { line("Theme", s.theme == .system ? "Follows this device" : s.theme == .light ? "Always light" : "Always night", .icTheme) }
                        .pickerStyle(.menu).tint(p.pipInk)
                        toggle("In-app sounds", "A chime when you log", s.sound ? .icSound : .icMute, bind(\.sound))
                    } header: { header("Look and sound") }
    }

    @ViewBuilder private var keeping: some View {
                    Section {
                        Button { card = true } label: { line("My medicines card", "A list for your doctor", .icCard, chevron: true) }
                        ShareLink(item: SharedText(name: "tend.ics", text: buildIcs(store.meds.active, store.routines)), preview: SharePreview("Tend, the next 30 days")) { line("Add to calendar", "The next 30 days as alerts", .icCalendar, chevron: true) }
                        Button { saving = true } label: { line("Back up", "Save everything to a file", .icDownload, chevron: true) }
                        Button { restoring = true } label: { line("Restore", "Open a Tend backup", .icUpload, chevron: true) }
                    } header: { if !roomy { header("Share and keep") } }
                    Section {
                        Group {
                            Text("Everything stays on this device. Reminders are local notifications: no account and no server.")
                            Text("Tend is not medical advice and doesn’t check interactions. Ask your doctor or pharmacist.")
                            Text("Gabarito and Rethink Sans, both under the SIL Open Font License. Made by Ashwin.")
                        }
                        .font(.ui(14)).foregroundStyle(p.soft)
                    } header: { header("About") }
    }

    private func header(_ t: String) -> some View { Text(t).font(.display(16, .bold)).foregroundStyle(p.soft).textCase(nil).oneLine() }

    private func toggle(_ title: String, _ hint: String, _ icon: ImageResource, _ on: Binding<Bool>) -> some View {
        Toggle(isOn: on) { line(title, hint, icon) }.tint(p.pipDeep)
    }

    private func line(_ title: String, _ hint: String, _ icon: ImageResource, chevron: Bool = false) -> some View { SettingLine(title: title, hint: hint, icon: icon, chevron: chevron) }
}

struct SettingLine: View {
    var title: String
    var hint: String?
    var icon: ImageResource
    var chevron = false
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 14) {
            Glyph(icon, size: 24).foregroundStyle(p.pipInk).frame(width: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.ui(17, .medium)).foregroundStyle(p.ink).oneLine()
                if let hint { Text(hint).font(.ui(14)).foregroundStyle(p.soft).oneLine() }
            }
            Spacer(minLength: 0)
            if chevron { Glyph(.icNext, size: 16).foregroundStyle(p.soft) }
        }
        .contentShape(.rect)
    }
}

private struct NameRow: View {
    @State private var name = Store.shared.settings.name
    @FocusState private var typing: Bool
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 14) {
            Glyph(.icYou, size: 24).foregroundStyle(p.pipInk).frame(width: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text("Your name").font(.ui(17, .medium)).foregroundStyle(p.ink).oneLine()
                Text("For the greeting").font(.ui(14)).foregroundStyle(p.soft).oneLine()
            }
            TextField("Add", text: $name).focused($typing).multilineTextAlignment(.trailing).font(.ui(17)).foregroundStyle(p.pipInk)
                .textContentType(.givenName).textInputAutocapitalization(.words).submitLabel(.done).frame(minWidth: 70, minHeight: 44)
                .accessibilityLabel("Your name").dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .contentShape(.rect).onTapGesture { typing = true }
        .onChange(of: typing) { if !typing { save() } }
        .onChange(of: Store.shared.settings.name) { _, now in if !typing { name = now } }
        .onDisappear(perform: save)
    }

    private func save() {
        name = tidyName(name)
        if name != Store.shared.settings.name { Store.shared.settings { $0.name = name } }
    }
}

private struct TravelRows: View {
    @State private var store = Store.shared
    @State private var picking = false
    @Environment(\.palette) private var p

    var body: some View {
        let t = store.settings.travel
        let here = Clock.deviceZone().identifier
        Toggle(isOn: Binding(get: { t.keepHome }, set: { v in withAnimation { store.settings { $0.travel.mode = v ? "home" : "local" } } })) {
            SettingLine(title: "Keep home time", hint: t.keepHome ? "Doses stay on \(zoneName(t.home)) time" : "Doses follow local time", icon: .icGlobe)
        }
        .tint(p.pipDeep)
        if t.keepHome {
            Button { picking = true } label: { SettingLine(title: zoneName(t.home), hint: "Home time zone", icon: .icHome, chevron: true) }
                .sheet(isPresented: $picking) { ZonePicker() }
            if t.home != here {
                Button("Make \(zoneName(here)) home") { store.settings { $0.travel = Travel(mode: "home", home: here, seen: here) } }.foregroundStyle(p.pipInk).oneLine()
            }
        }
    }
}

private struct ZonePicker: View {
    @State private var query = ""
    @State private var store = Store.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p

    var body: some View {
        let needle = query.lowercased().replacingOccurrences(of: " ", with: "_")
        NavigationStack {
            List(TimeZone.knownTimeZoneIdentifiers.filter { needle.isEmpty || $0.lowercased().contains(needle) }, id: \.self) { z in
                Button {
                    store.settings { $0.travel.home = z }
                    dismiss()
                } label: {
                    HStack {
                        Text(z.replacingOccurrences(of: "_", with: " ")).oneLine()
                        Spacer()
                        if z == store.settings.travel.home { Glyph(.icCheck, size: 22).foregroundStyle(p.pipInk) }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain).listRowBackground(p.card)
            }
            .scrollContentBackground(.hidden).background(p.milk)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search a city")
            .navigationTitle("Home time zone").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", image: .icClose) { dismiss() } } }
        }
        .presentationDetents([.medium, .large]).modifier(Themed())
    }
}

struct MealTimes: View {
    @State private var store = Store.shared
    @Environment(\.palette) private var p

    var body: some View {
        let split = store.routines.contains { $0.weekend != nil }
        Form {
            Group {
                Section {
                    ForEach(RoutineId.allCases) { row($0, weekend: false) }
                } header: { Text(split ? "Weekdays" : "Every day").font(.display(16, .bold)).foregroundStyle(p.soft).oneLine() } footer: {
                    Text("Shared by every medicine linked to a meal, waking or bedtime. Fixed clock times stay put.").font(.ui(13)).foregroundStyle(p.soft)
                }
                Section {
                    Toggle(isOn: Binding(get: { split }, set: { on in
                        store.settings { s in s.routines = RoutineId.allCases.map { var r = s.routine($0); r.weekend = on ? r.weekend ?? r.weekday : nil; return r } }
                    })) { SettingLine(title: "Different on weekends", hint: "Saturday and Sunday", icon: .icCalendar) }.tint(p.pipDeep)
                    if split { ForEach(RoutineId.allCases) { row($0, weekend: true) } }
                }
            }
            .listRowBackground(p.card)
        }
        .scrollContentBackground(.hidden).background(p.milk).gutters()
        .navigationTitle("Meal & sleep times").navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ id: RoutineId, weekend: Bool) -> some View {
        let n = store.meds.active.filter { $0.schedule.anchors?.contains { $0.routine == id } == true }.count
        return MealRow(id: id, weekend: weekend, hint: n > 0 ? plural(n, "medicine") : nil)
    }
}

struct MealRow: View {
    var id: RoutineId
    var weekend = false
    var hint: String?
    var wait: Double?
    @State private var ready = false
    @State private var store = Store.shared
    @Environment(\.palette) private var p

    var body: some View {
        let r = store.settings.routine(id)
        let time = Binding(get: { weekend ? r.weekend ?? r.weekday : r.weekday }, set: { v in
            store.settings { $0.set(id) { if weekend { $0.weekend = v } else { $0.weekday = v } } }
        })
        if wait == nil || ready {
            DatePicker(selection: time.asTime, displayedComponents: .hourAndMinute) { title }
        } else {
            HStack {
                title
                Spacer(minLength: 8)
                Text(time.asTime.wrappedValue.formatted(date: .omitted, time: .shortened)).font(.system(size: 17)).foregroundStyle(Color(.label)).padding(.horizontal, 11).frame(height: 34.5).background(Color(.tertiarySystemFill), in: .capsule)
            }
            .task {
                try? await Task.sleep(for: .seconds(wait ?? 0))
                ready = true
            }
        }
    }

    private var title: some View {
        HStack(spacing: 12) {
            SceneIcon(scene: id.scene)
            VStack(alignment: .leading, spacing: 0) {
                Text(id.name).font(.ui(17, .medium)).oneLine()
                if let hint { Text(hint).font(.ui(13)).foregroundStyle(p.soft).oneLine() }
            }
        }
    }
}

struct BackupFile: FileDocument {
    static let readableContentTypes = [UTType.json]
    var data = Data()

    @MainActor init() { data = (try? exportBackup(Store.shared.state.book, Store.shared.routines, name: Store.shared.settings.name)) ?? Data() }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

private struct Restoring: ViewModifier {
    @Binding var open: Bool
    var done: () -> Void

    func body(content: Content) -> some View {
        content.fileImporter(isPresented: $open, allowedContentTypes: [.json, .plainText, .data]) { result in
            guard case .success(let url) = result else { return }
            let held = url.startAccessingSecurityScopedResource()
            defer { if held { url.stopAccessingSecurityScopedResource() } }
            let store = Store.shared, router = Router.shared
            do {
                let b = try readBackup(try Data(contentsOf: url))
                let prev = store.state
                store.update { s in
                    (s.meds, s.logs) = (b.meds.byCreation, b.logs)
                    if let r = b.routines, !r.isEmpty { s.settings.routines = r }
                    if let n = b.name { s.settings.name = tidyName(n) }
                }
                router.say("Backup restored") { store.update { s in (s.meds, s.logs, s.settings.routines, s.settings.name) = (prev.meds, prev.logs, prev.settings.routines, prev.settings.name) } }
                done()
            } catch is NotABackup {
                router.say("That file isn’t a Tend backup")
            } catch {
                router.say("Couldn’t read that file")
            }
        }
    }
}

extension View {
    func restoring(_ open: Binding<Bool>, done: @escaping () -> Void = {}) -> some View { modifier(Restoring(open: open, done: done)) }
}

struct DoctorCard: View {
    @State private var store = Store.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    @Environment(\.displayScale) private var scale

    var body: some View {
        let meds = store.meds.active
        let when = fmtDay(dayKey(), "d MMMM yyyy")
        let text = doctorCardText(meds, when)
        NavigationStack {
            ScrollView {
                if meds.isEmpty { Text("Nothing added yet.").foregroundStyle(p.soft).padding(.top, 40) } else { CardList(meds: meds).padding(16) }
            }
            .frame(maxWidth: .infinity).modifier(Frosted())
            .navigationTitle("My medicines").navigationSubtitle("As of \(when)").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", image: .icClose) { dismiss() } }
                ToolbarItem { Button("Copy", image: .icCopy) { UIPasteboard.general.string = text; Feels.success() } }
                ToolbarItem {
                    Menu("Share", image: .icShare) {
                        ShareLink("As text", item: text)
                        if let image = picture(meds, when) { ShareLink("As an image", item: image, preview: SharePreview("My medicines", image: image)) }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large]).modifier(Themed())
    }

    private func picture(_ meds: [Medicine], _ when: String) -> Image? {
        let r = ImageRenderer(content: VStack(alignment: .leading, spacing: 14) {
            Text("My medicines").font(.display(30))
            Text("As of \(when)").font(.ui(15)).foregroundStyle(Palette.light.soft)
            CardList(meds: meds)
        }
        .padding(24).frame(width: 390).background(Palette.light.milk).foregroundStyle(Palette.light.ink).environment(\.palette, .light))
        r.scale = 3
        return r.uiImage.map(Image.init(uiImage:))
    }
}

private struct CardList: View {
    var meds: [Medicine]
    @Environment(\.palette) private var p

    var body: some View {
        VStack(spacing: 10) {
            ForEach(meds) { m in
                let parts = scheduleParts(m.schedule)
                HStack(alignment: .top, spacing: 12) {
                    PillChip(m, size: 44)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(m.name).font(.display(17, .bold)).noteLines()
                        Note(doseLine(m)).font(.ui(15))
                        Text(parts.days).font(.ui(15)).foregroundStyle(p.soft).oneLine()
                        if let t = parts.times { Text(t.capitalizedFirst).font(.ui(15)).foregroundStyle(p.soft).noteLines() }
                    }
                    Spacer(minLength: 0)
                }
                .padding(12).background(p.card, in: .rect(cornerRadius: 22))
            }
        }
    }
}
