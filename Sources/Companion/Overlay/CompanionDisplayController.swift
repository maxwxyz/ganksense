import AppKit
import SwiftUI
import Observation
import CompanionCore

extension NSScreen {
    var companionID: String? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.stringValue
    }
}

private final class CompanionPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// A normal-level, nonactivating auxiliary window. Its lifecycle is independent of the Tab overlay.
@MainActor
final class CompanionDisplayController {
    private let model: AppModel
    private var window: NSPanel?
    private var manualWindow: NSWindow?

    func showWindow() {
        let board = manualWindow ?? {
            let w = NSWindow(contentViewController: NSHostingController(rootView: CompanionBoard(model: model, close: nil)))
            w.title = "GankSense"
            w.styleMask = [.titled, .closable, .resizable, .miniaturizable]
            w.contentMinSize = NSSize(width: 640, height: 420)
            w.setContentSize(NSSize(width: 920, height: 770))
            w.isReleasedWhenClosed = false
            w.center()
            manualWindow = w
            return w
        }()
        NSApp.activate()
        board.makeKeyAndOrderFront(nil)
    }

    private func eligible(_ c: Coordinator) -> Bool {
        guard !c.settings.companionDisplay.isEmpty else { return false }
        if c.tft.active { return c.tft.phase == .inProgress || c.tft.phase == .lobby }
        return c.phase == .client(.champSelect) || c.phase == .inGame
    }
    private var observer: NSObjectProtocol?
    private var tracking: Task<Void, Never>?
    private var running = false
    private var dismissed = false

    init(model: AppModel) { self.model = model }

    func start() {
        running = true
        GameScreen.companionScreen = { [weak self] in
            guard let self else { return nil }
            if let window, window.isVisible { return window.screen?.companionID }
            if let manualWindow, manualWindow.isVisible { return manualWindow.screen?.companionID }
            return nil
        }
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.window?.orderOut(nil)
                self?.place()
            }
        }
        observe()
    }

    func stop() {
        running = false
        GameScreen.companionScreen = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        tracking?.cancel()
        window?.orderOut(nil)
    }

    private func observe() {
        guard running else { return }
        let c = model.coordinator
        let enabled = withObservationTracking {
            eligible(c)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
        if !enabled {
            tracking?.cancel()
            tracking = nil
            window?.orderOut(nil)
            dismissed = false
            model.overlayDiagnostics.record(.second, c.settings.companionDisplay.isEmpty ?
                "Disabled in Overlay settings" : "Waiting for draft, a game or TFT")
            return
        }
        place()
        guard tracking == nil else { return }
        tracking = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
                self?.place()
            }
        }
    }

    private func place() {
        let c = model.coordinator
        let screens = NSScreen.screens
        guard running, eligible(c) else { window?.orderOut(nil); return }
        guard !dismissed, screens.count > 1 else {
            window?.orderOut(nil)
            model.overlayDiagnostics.record(.second, dismissed ? "Dismissed" : "No second display connected")
            return
        }
        let inGame = c.tft.active ? c.tft.phase == .inProgress : c.phase == .inGame
        let tftPID = c.tft.active ? NSRunningApplication.runningApplications(
            withBundleIdentifier: "com.riotgames.league.teamfighttactics").first?.processIdentifier : nil
        let league: String?
        if inGame {
            // Use the display ID directly. AppKit frames can lag behind a full-screen switch.
            league = GameScreen.gameDisplay(preferred: c.settings.gameDisplay,
                                             companion: c.settings.companionDisplay,
                                             processID: tftPID).map { String($0) }
        } else {
            league = ClientWindow.frame().flatMap { frame in
                screens.first { $0.frame.contains(CGPoint(x: frame.midX, y: frame.midY)) }?.companionID
            }
        }
        guard let id = CompanionDisplay.target(c.settings.companionDisplay, screens: screens.compactMap(\.companionID),
                                               league: league),
              let target = screens.first(where: { $0.companionID == id }) else {
            window?.orderOut(nil)
            model.overlayDiagnostics.record(.second, league == nil ? "Cannot locate the League display" :
                "Selected display unavailable or in use by League")
            return
        }
        let panel = window ?? makePanel()
        if panel.isVisible, panel.screen?.companionID == id { return }
        let area = target.visibleFrame.insetBy(dx: 12, dy: 12)
        let width = min(area.width, 860)
        let height = min(area.height, 720)
        guard width >= 600, height >= 360 else {
            panel.orderOut(nil)
            model.overlayDiagnostics.record(.second, "Display area too small")
            return
        }
        panel.setFrame(NSRect(x: area.midX - width / 2, y: area.midY - height / 2, width: width, height: height),
                       display: true)
        panel.orderFrontRegardless()
        model.overlayDiagnostics.record(.second, "Shown on a separate display")
    }

    private func makePanel() -> NSPanel {
        let panel = CompanionPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: true)
        panel.level = .normal
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.backgroundColor = NSColor(LeagueTheme.navyDeep)
        let host = NSHostingView(rootView: CompanionBoard(model: model) { [weak self] in
            self?.dismissed = true
            self?.window?.orderOut(nil)
        })
        host.sizingOptions = []
        panel.contentView = host
        window = panel
        return panel
    }
}

private struct CompanionBoard: View {
    let model: AppModel
    let close: (() -> Void)?
    private var c: Coordinator { model.coordinator }

    private var caption: String {
        if c.tft.active { return "Teamfight Tactics" }
        switch c.phase {
        case .client(.champSelect): return "Champion select"
        case .inGame: return "Live game"
        case .postGame: return "Game review"
        case .client(.matchmaking): return "In queue"
        case .client(.readyCheck): return "Match found"
        default: return "Preparation"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("GANKSENSE").leagueLabel(color: LeagueTheme.gold, size: 15)
                Text(caption).font(.headline)
                Spacer()
                if c.liveStatus == .connected, let time = c.snapshot?.gameData?.gameTime, (0...86400).contains(time) {
                    Text(String(format: "%d:%02d", Int(time) / 60, Int(time) % 60))
                        .monospacedDigit().foregroundStyle(LeagueTheme.teal)
                }
                if let close {
                    Button(action: close) { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).help("Hide for this match")
                }
            }
            .padding(18)
            Divider()
            if c.tft.active {
                TFTWorkspace(model: model)
            } else {
                league
            }
        }
        .background(LeagueTheme.navyDeep)
        .foregroundStyle(LeagueTheme.text)
        .environment(\.colorScheme, .dark)
    }

    private var league: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if c.phase == .client(.champSelect) {
                    draft
                } else if c.phase != .inGame {
                    HStack {
                        Button("History") { model.openHistory?() }
                        if let record = c.latestReviewableRecord {
                            Button("Review last game") { model.openGameReview?(record) }
                        }
                        Button("Teamfight Tactics") { model.openTFT?() }
                        Button("Settings") { model.openSettings?() }
                    }
                    PracticeEditor(model: model)
                    ClientSection(model: model)
                } else if let snapshot = c.snapshot, c.liveStatus == .connected {
                    live(snapshot)
                    if let timeline = c.paceTimeline {
                        PaceChart(timeline: timeline).padding(12).leaguePanel()
                    }
                    MatchDashboard(model: model, snapshot: snapshot)
                } else {
                    Text(c.waitingForPlayer ? "Waiting for your champion" : "Waiting for live game data")
                    if let plan = c.loadingPlan { Text(plan) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
        }
    }

    @ViewBuilder private var draft: some View {
        if model.draftStep != .finish {
            DraftBanner(model: model, width: 550, slim: false)
        }
        DraftControls(model: model)
        if let build = model.shownBuild {
            Text(build.champion).font(.largeTitle.bold())
            Text(build.source == .template ? "Built-in build" : "OP.GG build").leagueLabel(color: LeagueTheme.gold)
            items(build.starter, title: "Start")
            items(build.core, title: "Core")
        } else {
            Text("Waiting for your pick").font(.title2)
        }
        if let advice = c.advisor.advice {
            if let rune = model.shownRunes?.keystoneName { Text(rune).font(.headline) }
            Text((advice.spellNames + [advice.skillMax.joined(separator: " → ")]).filter { !$0.isEmpty }.joined(separator: "   ·   "))
        }
        if let tip = c.advisor.matchup?.tip { Text(tip) }
        if let goal = c.settings.effectiveGoal() { Text(goal.title).foregroundStyle(LeagueTheme.teal) }
    }

    @ViewBuilder private func items(_ ids: [Int], title: String) -> some View {
        if !ids.isEmpty {
            Text(title).leagueLabel()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .leading)], spacing: 8) {
                ForEach(Array(ids.enumerated()), id: \.offset) { _, id in
                    HStack {
                        ItemIcon(url: model.itemIconURL(id), size: 36, frameColor: LeagueTheme.gold)
                        Text(c.itemCatalog?.item(id)?.name ?? "Item \(id)").font(.callout.weight(.medium))
                    }
                }
            }
        }
    }

    private func live(_ snapshot: LiveGameSnapshot) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                if let info = MatchInsights(snapshot) {
                    MatchInsightsCard(insights: info, comparison: c.liveComparison)
                }
                if let pace = c.livePace { PaceCard(pace: pace, expanded: true) }
                if let buy = c.suggestion {
                    NextBuyCard(suggestion: buy, iconURL: model.itemIconURL(buy.next.id),
                                thenIconURL: buy.then.flatMap { model.itemIconURL($0.id) })
                    if let catalog = c.itemCatalog, let me = snapshot.me {
                        let parts = ShoppingPlan.components(target: buy.next.id, catalog: catalog, inventory: me.items.map(\.itemID))
                        ForEach(Array(parts.enumerated()), id: \.offset) { _, item in
                            HStack {
                                ItemIcon(url: model.itemIconURL(item.id), size: 26, frameColor: LeagueTheme.bronze)
                                Text(item.name)
                                Spacer()
                                Text("\(item.cost)g").monospacedDigit().foregroundStyle(LeagueTheme.gold)
                            }
                        }
                    }
                }
                if let comparison = c.personalComparison { Text(comparison) }
                if let goal = c.goalProgress { GoalBadge(progress: goal) }
            }.frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 12) {
                if let tip = c.liveTip { CoachingCard(tip: tip) }
                if !c.buffReadings.isEmpty { BuffTimerCard(readings: c.buffReadings) }
                if let lead = c.goldLead { GoldLeadCard(lead: lead) }
                if let threat = c.threat, !snapshot.enemies.isEmpty {
                    DamageMix(adShare: threat.adShare)
                    if threat.heavyCC { Text("Enemy team has heavy crowd control").foregroundStyle(LeagueTheme.gold) }
                }
                if let jungler = c.jungler { JunglerRow(status: jungler) }
                if let spike = c.spikeAlerts.first { SpikeRow(alert: spike) }
                if !c.augments.isEmpty { AugmentsCard(augments: c.augments) }
                if let tip = c.advisor.matchup?.tip { Text(tip) }
            }.frame(maxWidth: .infinity)
        }
        .environment(\.hudScale, 1.05)
    }
}
