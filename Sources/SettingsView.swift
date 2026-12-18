import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject var settings: IslandSettings
    @State private var loginEnabled = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var confirmReset = false

    /// Each display name once. Two identical monitors share a name, and a list with the same entry
    /// twice confuses the picker.
    private var screenNames: [String] {
        var seen = Set<String>()
        return NSScreen.screens.map(\.localizedName).filter { seen.insert($0).inserted }
    }

    private var screenSize: CGSize {
        settings.resolvedScreen?.frame.size ?? CGSize(width: 1680, height: 1050)
    }

    var body: some View {
        Form {
            Section {
                Toggle("Show Island", isOn: $settings.isVisible)
                Picker("Display", selection: $settings.screenName) {
                    Text("Automatic (Built-in Display)").tag("")
                    ForEach(screenNames, id: \.self) { name in
                        Text(name).tag(name)
                    }
                    // A display that was chosen but is unplugged right now. The island falls back to the
                    // built-in display until it's back.
                    if !settings.screenName.isEmpty, !NSScreen.screens.contains(where: { $0.localizedName == settings.screenName }) {
                        Text("\(settings.screenName) (Not Connected)").tag(settings.screenName)
                    }
                }
            }

            Section("Your Mac") {
                LabeledContent("Model", value: MacModels.current?.name ?? MacModels.identifier)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: modelStatus.icon).foregroundStyle(modelStatus.color)
                    Text(modelStatus.text).foregroundStyle(.secondary)
                }
                .font(.callout)
            }

            Section("Interaction") {
                Picker("Open Island", selection: $settings.openMode) {
                    ForEach(OpenMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                Toggle("Show Music While Playing", isOn: $settings.showMusicWhilePlaying)
                Toggle("Open and Close With ⌃⌥N", isOn: $settings.shortcut)
                    .disabled(settings.openMode == .never)
                if settings.shortcut && settings.shortcutTaken {
                    Text("Another app already uses Control-Option-N, so it can't be used here.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle("Show Apps in the Island", isOn: $settings.showApps)
                ForEach(settings.apps.compactMap(IslandApp.init(id:))) { app in
                    HStack(spacing: 10) {
                        Image(nsImage: app.icon).resizable().interpolation(.high).frame(width: 22, height: 22)
                        Text(app.name)
                        Spacer()
                        Button { settings.removeApp(app.id) } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove \(app.name)")
                        .accessibilityLabel("Remove \(app.name)")
                    }
                }
                HStack {
                    Button("Add Apps…") { AppPicker.choose { settings.addApps($0) } }
                        .disabled(settings.apps.count >= IslandSettings.maxApps)
                    Spacer()
                    Text("\(settings.apps.count) of \(IslandSettings.maxApps)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Apps")
            } footer: {
                Text("Drag an app from the Dock or Finder onto the island, or add it here. Click an app in the open island to open it, or right-click it to remove it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Battery and Charging", isOn: $settings.batteryActivity)
                Toggle("Headphones", isOn: $settings.headphonesActivity)
                Toggle("Volume", isOn: $settings.volumeActivity)
                Toggle("Timer", isOn: $settings.timerActivity)
            } header: {
                Text("Live Activities")
            } footer: {
                Text("The island stretches out for a moment when you plug in your Mac, when the battery drops to 20 and 10 percent, when headphones connect, and when you change the volume. Start a timer from the open island or the menu bar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Presets") {
                HStack(spacing: 8) {
                    ForEach(IslandPreset.allCases) { preset in
                        Button(preset.title) { settings.apply(preset) }
                            .frame(maxWidth: .infinity)
                    }
                }
            }

            Section("Size") {
                SliderRow(title: "Width", value: $settings.width,
                          range: 20...Double(screenSize.width))
                SliderRow(title: "Height (top to bottom)", value: $settings.height,
                          range: 8...Double(screenSize.height))
            }

            Section("Corners") {
                SliderRow(title: "Bottom Corner Radius", value: $settings.bottomRadius, range: 0...160)
                SliderRow(title: "Shoulders", value: $settings.topRadius, range: 0...40)
            }

            Section {
                Toggle("Spring Animation", isOn: $settings.springAnimation)
                Toggle("Open at Login", isOn: Binding(
                    get: { loginEnabled },
                    set: { setLaunchAtLogin($0) }
                ))
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
                HStack {
                    Text("All Settings")
                    Spacer()
                    Button("Reset to Defaults…") { confirmReset = true }
                }
            } footer: {
                Text("Point at the island to open the player. Everywhere else, clicks go straight through to the menu bar. You can open these settings any time from the notch icon in the menu bar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Notch Island \(Self.version)").font(.system(size: 13, weight: .semibold))
                        Text("Free and open source").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Link("Website", destination: URL(string: "https://sinqanz.github.io/notch-island/")!)
                    Link("What's New", destination: URL(string: "https://github.com/sinqanz/notch-island/blob/main/CHANGELOG.md")!)
                    Link("Report a Bug", destination: URL(string: "https://github.com/sinqanz/notch-island/issues/new?template=bug-report.yml")!)
                }
                .font(.system(size: 13))
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Reset all settings?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { settings.resetToDefaults() }
        } message: {
            Text("Size, corners, display and how the island opens go back to how they were when you first opened Notch Island. Open at Login stays as it is.")
        }
        // Open at Login can also be changed in System Settings, so check again whenever the window comes back.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            loginEnabled = SMAppService.mainApp.status == .enabled
        }
        .frame(width: 480)
        // Never taller than the screen: below that the form scrolls instead of disappearing behind the Dock.
        .frame(maxHeight: Self.maxHeight)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The version from the app's Info.plist, like "2.2".
    private static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    /// The room left on the screen for the window, minus its title bar and a little margin.
    private static var maxHeight: CGFloat {
        let visible = NSScreen.main?.visibleFrame.height ?? 800
        return max(visible - 90, 420)
    }

    private var modelStatus: (icon: String, color: Color, text: String) {
        if let model = MacModels.current {
            return ("checkmark.seal.fill", .green, "Fine-tuned since version \(model.since). The island is the size of a real notch.")
        }
        if MacModels.hasRealNotch {
            return ("checkmark.circle.fill", .green, "Real notch found. The island takes on its exact size.")
        }
        return ("clock", .orange, "Not fine-tuned for this Mac yet, but it works all the same. New models arrive regularly.")
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = "Couldn't change Open at Login: \(error.localizedDescription). Move Notch Island to your Applications folder first."
        }
        loginEnabled = SMAppService.mainApp.status == .enabled
    }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                TextField("", value: clamped, format: .number.precision(.fractionLength(0)))
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 64)
                Text("pt").foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range)
                .labelsHidden()
                .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 2)
    }

    /// Typed values are kept inside the slider's range, so "-50" or "0" can't break the island.
    private var clamped: Binding<Double> {
        Binding(get: { value }, set: { value = min(max($0, range.lowerBound), range.upperBound) })
    }
}
