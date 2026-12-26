import PokekuteCore
import SwiftUI

/// SwiftUI settings form. Every control writes straight through `AppModel.updateSettings`, so
/// changes apply to the live pet and persist immediately.
@MainActor
struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            characterSection
            placementSection
            behaviourSection
            breakReminderSection
            generalSection
        }
        .formStyle(.grouped)
        .frame(minWidth: 480, minHeight: 720)
    }

    // MARK: - Sections

    private var characterSection: some View {
        Section {
            Picker("Character", selection: binding(\.characterID)) {
                ForEach(model.characters, id: \.id) { character in
                    Text(character.name).tag(character.id)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Button("Add Character from Image…") {
                        model.addCharacterFromImage()
                    }
                    Button("How to Add Characters…") {
                        model.showCharacterHelp()
                    }
                }
                HStack {
                    Button("Reveal Characters Folder") {
                        model.revealCharactersFolder()
                    }
                    Button("Reload Characters") {
                        model.reloadCharacters()
                    }
                }
            }
            if let error = model.characterImportError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !model.loadIssues.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(model.loadIssues) { issue in
                        Label {
                            Text("\(issue.source): \(issue.message)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }
        } header: {
            Text("Character")
        } footer: {
            Text("Add a character from an image, or drop Name.pokechar bundles into the Characters folder. "
                + "Drag the pet with the mouse to move it anywhere; its next move runs to the next perch.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var placementSection: some View {
        Section("Placement") {
            Picker("Perch", selection: binding(\.perch)) {
                ForEach(Perch.allCases, id: \.self) { perch in
                    Text(perch.title).tag(perch)
                }
            }
            Picker("Display", selection: binding(\.displayID)) {
                Text("Automatic").tag(UInt32?.none)
                ForEach(model.screens, id: \.id) { screen in
                    Text(displayTitle(for: screen)).tag(Optional(screen.id))
                }
            }
            Picker("Size", selection: binding(\.size)) {
                ForEach(PetSize.allCases, id: \.self) { size in
                    Text(size.title).tag(size)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private var behaviourSection: some View {
        Section("Behaviour") {
            Toggle("React to typing and clicks", isOn: binding(\.reactToActivity))
            Picker("Sensitivity", selection: binding(\.sensitivity)) {
                ForEach(ReactionSensitivity.allCases, id: \.self) { sensitivity in
                    Text(sensitivityTitle(sensitivity)).tag(sensitivity)
                }
            }
            .disabled(!model.settings.reactToActivity)
            Picker("Take a nap", selection: binding(\.napTimeout)) {
                ForEach(NapTimeout.allCases, id: \.self) { timeout in
                    Text(timeout.title).tag(timeout)
                }
            }
            Toggle("Idle flourishes", isOn: binding(\.idleFlourishes))
            Toggle("Roam between perches", isOn: binding(\.roamEnabled))
            Picker("Roam interval", selection: binding(\.roamInterval)) {
                ForEach(RoamInterval.allCases, id: \.self) { interval in
                    Text(interval.title).tag(interval)
                }
            }
            .disabled(!model.settings.roamEnabled)
        }
    }

    private var breakReminderSection: some View {
        Section {
            Picker("Remind me after", selection: binding(\.breakReminderInterval)) {
                ForEach(BreakReminderInterval.allCases, id: \.self) { interval in
                    Text(interval.title).tag(interval)
                }
            }
            .disabled(model.breakReminder.isRunning)
            HStack {
                Button(breakReminderButtonTitle) {
                    if model.breakReminder.isActive {
                        model.stopBreakReminder()
                    } else {
                        model.startBreakReminder()
                    }
                }
                Button("Test Pikachu Sound") {
                    model.playBreakReminderSound()
                }
            }
            breakReminderStatus
        } header: {
            Text("Break Reminder")
        } footer: {
            Text("Runs while Pokekute is open. When time is up, Pikachu cheers and plays its sound to remind you to step away.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var breakReminderButtonTitle: String {
        switch model.breakReminder.phase {
        case .idle: return "Start Timer"
        case .running: return "Stop Timer"
        case .finished: return "Dismiss"
        }
    }

    @ViewBuilder
    private var breakReminderStatus: some View {
        switch model.breakReminder.phase {
        case .idle:
            Text("Start a timer for a focused stretch; Pikachu will remind you when it is time for a break.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        case .running:
            Label("Next break in \(model.breakReminder.remainingText)", systemImage: "timer")
        case .finished:
            Label("Time for a break! Pikachu sounded the alarm.", systemImage: "bell.fill")
                .foregroundStyle(.orange)
        }
    }

    private var generalSection: some View {
        Section("General") {
            Toggle("Show over full-screen apps", isOn: binding(\.showOverFullScreen))
            Toggle("Launch at Login", isOn: binding(\.launchAtLogin))
            if let error = model.loginItemError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Reset to Defaults") {
                    model.resetSettings()
                }
            }
        }
    }

    // MARK: - Helpers

    private func binding<Value>(_ keyPath: WritableKeyPath<PokekuteSettings, Value>) -> Binding<Value> {
        Binding(
            get: { model.settings[keyPath: keyPath] },
            set: { newValue in
                model.updateSettings { $0[keyPath: keyPath] = newValue }
            }
        )
    }

    private func displayTitle(for screen: ScreenInfo) -> String {
        let suffix = screen.hasNotch ? " · notch" : ""
        return "\(screen.name)\(suffix)"
    }

    private func sensitivityTitle(_ sensitivity: ReactionSensitivity) -> String {
        switch sensitivity {
        case .relaxed: return "Relaxed (12 presses/s)"
        case .balanced: return "Balanced (8 presses/s)"
        case .energetic: return "Energetic (5 presses/s)"
        }
    }
}
