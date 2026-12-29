import SwiftUI
import AppKit
import UserNotifications
import CompanionCore

struct SetupStatusView: View {
    let model: AppModel
    @State private var notifications = "Checking"
    @State private var windowFound = false
    @State private var lastAnswer: Date?
    @State private var totals = ""
    @State private var testing = false
    @State private var result: Bool?
    @State private var test: Task<Void, Never>?
    @State private var failed = false
    @State private var copied = false

    private var coordinator: Coordinator { model.coordinator }

    var body: some View {
        if !coordinator.settings.setupComplete {
            SettingsSection(header: "Get started") {
                SettingRow(title: "1. Overlay position") {
                    Picker("Position", selection: model.setting(\.overlayCorner)) {
                        Text("Upper right").tag(OverlayAnchor.rightUpper)
                        Text("Middle right").tag(OverlayAnchor.rightMiddle)
                        Text("Upper left").tag(OverlayAnchor.leftUpper)
                        Text("Top centre").tag(OverlayAnchor.topCenter)
                    }.labelsHidden().fixedSize()
                }
                SettingRow(title: "2. One goal") {
                    Picker("Goal", selection: Binding<GoalPreset?>(
                        get: { coordinator.settings.goal?.preset },
                        set: { choice in
                            coordinator.setGoal(choice.map { Goal(preset: $0, target: coordinator.settings.target(for: $0),
                                                                  minutes: coordinator.settings.minutes(for: $0)) })
                        }
                    )) {
                        Text("No goal").tag(GoalPreset?.none)
                        ForEach(GoalPreset.allCases, id: \.self) { Text($0.title).tag(GoalPreset?.some($0)) }
                    }.labelsHidden()
                }
                SettingRow(title: "3. Build source", hint: "OP.GG receives your champion, role and game mode. See Privacy for details.") {
                    HStack {
                        Button("Built-in") { finish(useOnline: false) }
                        Button("Use OP.GG") { finish(useOnline: true) }
                    }
                }
            }
        }
        SettingsSection(header: "Connection status") {
            SettingRow(title: "League client") { Text(coordinator.clientStatus.rawValue) }
            RowDivider()
            SettingRow(title: "Live game") {
                Text(coordinator.liveStatus == .connected && coordinator.snapshot == nil
                     ? "Unsupported · " + SetupStatus.displayMode(coordinator.currentMode)
                     : coordinator.liveStatus.rawValue)
            }
            RowDivider()
            SettingRow(title: "Overlay", hint: overlayHint) {
                Button("Show for 5 s") { model.showOverlayPreview?() }
                    .disabled(model.showOverlayPreview == nil || coordinator.phase == .inGame)
            }
            RowDivider()
            SettingRow(title: "OP.GG", hint: coordinator.settings.useOPGG ? totals + " since launch" : "Off") {
                if !coordinator.settings.useOPGG {
                    Button("Use OP.GG") { model.onlineBuilds.wrappedValue = true }
                        .help("Send champion, role, mode and matchup queries to OP.GG")
                }
                else if failed { Text("Request failed · " + coordinator.buildStatus) }
                else if let lastAnswer { Text("Last reply \(lastAnswer, style: .relative) ago") }
                else { Text(coordinator.buildStatus) }
            }
            if coordinator.settings.useOPGG {
                RowDivider()
                SettingRow(title: "Check OP.GG", hint: "Tests Jinx ADC items without using the cache or your account.") {
                    Button(testing ? "Checking…" : "Test OP.GG") { checkProvider() }.disabled(testing || model.isDemo)
                }
                if let result {
                    Text(result ? "Received a usable item build." : "No usable build returned. Check the connection and response details above.")
                        .font(.caption).padding(10)
                }
            }
            RowDivider()
            SettingRow(title: "Notifications", hint: notifications) {
                Button("System Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
        HStack {
            Button("Refresh") { Task { await refresh() } }
            Spacer()
            Button(copied ? "Copied" : "Copy diagnostics") {
                let text = SetupStatus.diagnostics(version: AppModel.appVersion ?? "dev",
                    os: ProcessInfo.processInfo.operatingSystemVersionString, client: coordinator.clientStatus,
                    live: coordinator.liveStatus, mode: coordinator.currentMode,
                    online: coordinator.settings.useOPGG, failed: failed, windowFound: windowFound)
                NSPasteboard.general.clearContents()
                copied = NSPasteboard.general.setString(text, forType: .string)
            }
        }
        .task {
            await refresh()
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
                await readActivity()
            }
        }
        .onChange(of: coordinator.settings.useOPGG) { _, enabled in
            if !enabled { test?.cancel(); testing = false; result = nil }
        }
        .onDisappear { test?.cancel(); testing = false }
    }

    private func checkProvider() {
        guard coordinator.settings.useOPGG, !testing else { return }
        testing = true
        result = nil
        test = Task { @MainActor in
            let client = OPGGClient(cacheDir: FileManager.default.temporaryDirectory, patch: "unknown")
            guard !Task.isCancelled, coordinator.settings.useOPGG else { return }
            let valid = await client.testConnection()
            guard !Task.isCancelled else { return }
            result = valid
            testing = false
            await readActivity()
        }
    }

    private func readActivity() async {
        totals = await ProviderActivity.shared.summary
        lastAnswer = await ProviderActivity.shared.lastAnswer
        failed = await ProviderActivity.shared.failed
    }

    private var overlayHint: String {
        if !coordinator.settings.overlayEnabled { return "Disabled in Overlay settings" }
        if coordinator.phase == .inGame {
            if coordinator.waitingForPlayer { return "Waiting for League to identify your champion" }
            if coordinator.liveStatus != .connected { return "Waiting for live game data" }
            if coordinator.snapshot?.hasLiveFeatures != true { return "Unsupported game mode" }
            if !coordinator.gameClockRunning { return "Waiting for the game clock" }
            return "Return to League to see cards. Try Borderless if fullscreen hides them."
        }
        return windowFound ? "Game window found" : "Game window not found"
    }

    private func finish(useOnline: Bool) {
        var settings = coordinator.settings
        settings.useOPGG = useOnline
        settings.setupComplete = true
        coordinator.updateSettings(settings)
    }

    private func refresh() async {
        copied = false
        windowFound = GameScreen.gameWindowBounds() != nil
        await readActivity()
        guard Bundle.main.bundleIdentifier != nil else { notifications = "Unavailable"; return }
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional: notifications = "Allowed"
        case .denied: notifications = "Off"
        default: notifications = "Not requested"
        }
    }
}
