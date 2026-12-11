import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject var settings: IslandSettings
    @State private var loginEnabled = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    private var screenSize: CGSize {
        settings.resolvedScreen?.frame.size ?? CGSize(width: 1680, height: 1050)
    }

    var body: some View {
        Form {
            Section {
                Toggle("Insel anzeigen", isOn: $settings.isVisible)
                Picker("Bildschirm", selection: $settings.screenName) {
                    Text("Automatisch (MacBook-Display)").tag("")
                    ForEach(NSScreen.screens.map(\.localizedName), id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
            }

            Section("Dein Mac") {
                LabeledContent("Modell", value: MacModels.current?.name ?? MacModels.identifier)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: modelStatus.icon).foregroundStyle(modelStatus.color)
                    Text(modelStatus.text).foregroundStyle(.secondary)
                }
                .font(.callout)
            }

            Section("Vorlagen") {
                HStack(spacing: 8) {
                    ForEach(IslandPreset.allCases) { preset in
                        Button(preset.title) { settings.apply(preset) }
                            .frame(maxWidth: .infinity)
                    }
                }
            }

            Section("Größe") {
                SliderRow(title: "Breite", value: $settings.width,
                          range: 20...Double(screenSize.width))
                SliderRow(title: "Höhe (oben → unten)", value: $settings.height,
                          range: 8...Double(screenSize.height))
            }

            Section("Ecken") {
                SliderRow(title: "Rundung unten", value: $settings.bottomRadius, range: 0...160)
                SliderRow(title: "Übergang oben (Schultern)", value: $settings.topRadius, range: 0...40)
            }

            Section {
                Toggle("Federnde Animation", isOn: $settings.springAnimation)
                Toggle("Beim Anmelden automatisch starten", isOn: Binding(
                    get: { loginEnabled },
                    set: { setLaunchAtLogin($0) }
                ))
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
            } footer: {
                Text("Die Insel ist reine Deko und lässt alle Klicks durch. Die Einstellungen öffnest du jederzeit über das Notch-Symbol in der Menüleiste.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var modelStatus: (icon: String, color: Color, text: String) {
        if let model = MacModels.current {
            return ("checkmark.seal.fill", .green, "Abgestimmt seit Version \(model.since). Die Insel hat die Größe einer echten Notch.")
        }
        if MacModels.hasRealNotch {
            return ("checkmark.circle.fill", .green, "Echte Notch erkannt – die Insel übernimmt ihre Größe.")
        }
        return ("clock", .orange, "Noch nicht offiziell abgestimmt, funktioniert aber trotzdem. Neue Modelle kommen regelmäßig dazu.")
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = "Konnte Autostart nicht ändern: \(error.localizedDescription). Lege die App zuerst in den Programme-Ordner."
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
                TextField("", value: $value, format: .number.precision(.fractionLength(0)))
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
}
