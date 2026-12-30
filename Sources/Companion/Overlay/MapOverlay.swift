import AppKit
import SwiftUI
import CompanionCore

/// Only user-entered observations. The sketch is schematic, not a game image.
struct MapBoard: View {
    let model: AppModel
    var sample = false
    @State private var selected = MapBook.Kind.jungle
    @State private var camp = ""
    @State private var shared = true
    private let camps = ["Red","Blue","Gromp","Wolves","Raptors","Krugs","Crab","Herald","Grubs"]
    private var c: Coordinator { model.coordinator }
    private var now: Double { sample ? 100 : c.snapshot?.gameData?.gameTime ?? 0 }
    private var notes: [MapBook.Note] {
        if !sample { return c.mapBook.notes }
        var book = MapBook()
        book.place(.jungle,point:.init(x:0.33,y:0.34),now:91)
        return book.notes
    }

    var body: some View {
        VStack(spacing:4) {
            HStack(spacing:3) {
                ForEach(MapBook.Kind.allCases,id:\.rawValue) { kind in
                    Button { selected = kind; camp = "" } label: {
                        Text(LocalizedStringKey(kind.rawValue)).font(.system(size:11,weight:.bold))
                            .foregroundStyle(selected == kind ? Color.black : Color.white)
                            .padding(4).background(selected == kind ? LeagueTheme.teal : Color.white.opacity(0.13),
                                                   in:RoundedRectangle(cornerRadius:4))
                    }.buttonStyle(.plain)
                }
            }.disabled(sample)
            if !sample {
                HStack {
                    Menu(camp.isEmpty ? "Camp" : camp) {
                        ForEach(camps,id:\.self) { name in Button(name) { camp = name } }
                        Button("×") { camp = "" }
                    }
                    if !camp.isEmpty, Crest(rawValue:camp) == nil {
                        Stepper("\(c.settings.desk.durations[camp] ?? 0)s") {
                            change(5)
                        } onDecrement: { change(-5) }
                    } else if !camp.isEmpty {
                        Toggle(c.uiLanguage == "de" ? "Geteilt" : "Shared",isOn:$shared).toggleStyle(.checkbox)
                    } else {
                        Button("★") { c.camp("★",at:nil); model.feedback("★") }
                    }
                }.controlSize(.small)
            }
            ZStack {
                RoundedRectangle(cornerRadius:8).fill(Color(red:0.06,green:0.18,blue:0.17))
                Path { p in
                    p.move(to:.init(x:10,y:148))
                    p.addLine(to:.init(x:10,y:10))
                    p.addLine(to:.init(x:148,y:10))
                    p.addLine(to:.init(x:148,y:148))
                    p.addLine(to:.init(x:10,y:148))
                    p.addLine(to:.init(x:148,y:10))
                }.stroke(LeagueTheme.gold.opacity(0.65),lineWidth:5)
                Path { p in
                    p.move(to:.init(x:3,y:3))
                    p.addLine(to:.init(x:155,y:155))
                }.stroke(LeagueTheme.teal.opacity(0.5),lineWidth:7)
                ForEach(notes) { note in
                    VStack(spacing:0) {
                        if !sample, note.kind == .jungle, c.settings.artEnabled, let snapshot = c.snapshot,
                           let url = model.championIconURL(id:JunglerTracker.enemyJungler(in:snapshot)?.championID) {
                            ItemIcon(url:url,size:19,itemName:"JG")
                        }
                        Text(note.kind.rawValue + " \(Int(max(0,min(now-note.time,86400))))s")
                            .font(.system(size:10,weight:.bold)).foregroundStyle(.white)
                            .padding(2).background(note.kind == .danger ? Color.red : Color.black.opacity(0.88))
                    }.position(x:note.point.x*158,y:note.point.y*158)
                }
                if !sample {
                    MapInput { point, remove in
                        if remove {
                            c.camp("",at:point,erase:true)
                            c.placeMap(selected,point:point,remove:true)
                        } else if camp.isEmpty {
                            c.placeMap(selected,point:point)
                        } else if let crest = Crest(rawValue:camp) {
                            c.markBuff(crest,shared ? .dropped : .camp)
                            let seconds = c.buffReadings.first { $0.label == camp + " camp" }?.seconds ?? c.settings.campSeconds
                            c.camp(shared ? camp : camp+" camp",at:point,duration:seconds)
                            model.feedback(camp)
                        } else if let duration = c.settings.desk.durations[camp], duration > 0 {
                            c.camp(camp,at:point,duration:duration)
                            model.feedback(camp)
                        } else { model.feedback(c.uiLanguage == "de" ? "Dauer wählen" : "Choose seconds") }
                    }
                }
            }.frame(width:158,height:158)
            if sample { Text("Test HUD · 5 s") }
            else { Text("Click to mark · Right-click to remove") }
        }
        .font(.caption).foregroundStyle(LeagueTheme.text).padding(6)
        .frame(width:230,height:sample ? 222 : 254).background(Color.black.opacity(0.91),in:RoundedRectangle(cornerRadius:10))
        .environment(\.locale, Locale(identifier:c.uiLanguage))
    }
}

extension MapBoard {
    private func change(_ delta:Int) {
        var settings = c.settings
        settings.desk.durations[camp] = min(900,max(0,(settings.desk.durations[camp] ?? 0)+delta))
        c.updateSettings(settings)
    }
}

private struct MapInput: NSViewRepresentable {
    let onClick:(CGPoint,Bool) -> Void
    final class Surface: NSView {
        var click:((CGPoint,Bool) -> Void)?
        override var isFlipped: Bool { true }
        override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
        private func receive(_ e:NSEvent,_ right:Bool) {
            let p = convert(e.locationInWindow,from:nil)
            guard bounds.width > 0, bounds.height > 0 else { return }
            click?(.init(x:p.x/bounds.width,y:p.y/bounds.height),right)
        }
        override func mouseDown(with event:NSEvent) { receive(event,false) }
        override func rightMouseDown(with event:NSEvent) { receive(event,true) }
    }
    func makeNSView(context:Context) -> Surface { Surface() }
    func updateNSView(_ view:Surface, context:Context) { view.click = onClick }
}

@MainActor final class MapPanels {
    private static func make(interactive:Bool) -> GamePanel {
        let w = GamePanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:true)
        w.configureGamePanel(interactive:interactive)
        return w
    }
    private let board = make(interactive:true)
    private let border = make(interactive:false)
    private let glass = make(interactive:false)
    private var lastSize = CGSize.zero
    private var sampleMode:Bool?
    private var cancel:Task<Void,Never>?
    private var calibratingFrame:CGRect?
    private var first:CGPoint?
    var busy:Bool { border.isVisible }

    func close() {
        glass.orderOut(nil)
        board.orderOut(nil)
        border.orderOut(nil)
        cancel?.cancel()
        first = nil
        calibratingFrame = nil
    }
    func refresh(_ model:AppModel, area:GameScreen.Area?, show:Bool, sample:Bool) {
        guard let area else { close(); return }
        if let frame = calibratingFrame, frame != area.frame { close() }
        let settings = model.coordinator.settings
        let live = Self.rect(model,frame:area.frame)
        if !busy && !sample && !settings.desk.mapLayers.isEmpty &&
            (!settings.desk.manualMapOnly || settings.mapProfiles[model.calibrationID] != nil) {
            if glass.contentView == nil || lastSize != live.size {
                let host = NSHostingView(rootView:RiftLayer(model:model,size:live.size))
                host.sizingOptions = []
                glass.contentView = host
                lastSize = live.size
            }
            if glass.frame != live { glass.setFrame(live,display:true) }
            glass.ignoresMouseEvents = true
            glass.orderFrontRegardless()
        } else { glass.orderOut(nil) }
        guard !busy, show else { if board.isVisible { board.orderOut(nil) }; return }
        let left = model.leaguePreferences?.mapLeft ?? model.coordinator.settings.minimapLeft
        let r = area.visible
        let target = CGRect(x:left ? r.maxX-238 : r.minX+8,y:r.minY+8,width:230,height:sample ? 222 : 254)
        guard r.contains(target) else { board.orderOut(nil); return }
        if sampleMode != sample {
            sampleMode = sample
            let host = FirstClickHost(rootView:MapBoard(model:model,sample:sample))
            host.sizingOptions = []
            host.safeAreaRegions = []
            board.contentView = host
        }
        if board.frame != target { board.setFrame(target,display:true) }
        board.orderFrontRegardless()
    }

    static func rect(_ model:AppModel, frame:CGRect) -> CGRect {
        let settings = model.coordinator.settings
        if let local = settings.mapProfiles[model.calibrationID] {
            let r = local.offsetBy(dx:frame.minX,dy:frame.minY)
            if frame.contains(r), r.width > 0, r.height > 0 { return r }
        }
        return MapGeometry.estimate(frame,left:model.leaguePreferences?.mapLeft ?? settings.minimapLeft,
                                     scale:model.leaguePreferences?.scale ?? 1)
    }

    func preview(_ model:AppModel, frame:CGRect, learn:Bool) {
        close()
        let key = model.calibrationID
        let estimate = Self.rect(model,frame:frame)
        let surface = NSView(frame:CGRect(origin:.zero,size:frame.size))
        let outline = NSView(frame:estimate.offsetBy(dx:-frame.minX,dy:-frame.minY))
        outline.wantsLayer = true
        outline.layer?.borderColor = NSColor.systemTeal.cgColor
        outline.layer?.borderWidth = 3
        surface.addSubview(outline)
        let message = NSTextField(labelWithString:learn
            ? (model.coordinator.uiLanguage == "de" ? "Zwei gegenüberliegende Ecken anklicken · Rechtsklick bricht ab" : "Click opposite map corners · Right-click cancels")
            : (model.coordinator.uiLanguage == "de" ? "Vorschau der Minikarte" : "Minimap preview"))
        message.textColor = .white
        message.backgroundColor = .black
        message.drawsBackground = true
        message.sizeToFit()
        message.setFrameOrigin(.init(x:(frame.width-message.frame.width)/2,y:frame.height-90))
        surface.addSubview(message)
        if learn {
            let clicks = MapInput.Surface(frame:surface.bounds)
            clicks.click = { [weak self,weak model] p, right in
                guard let self, let model else { return }
                guard !right, model.calibrationID == key, TabWatcher.isGame(NSWorkspace.shared.frontmostApplication)
                else { self.close(); return }
                let point = CGPoint(x:frame.minX+p.x*frame.width,y:frame.maxY-p.y*frame.height)
                guard let a = self.first else {
                    self.first = point
                    message.stringValue = model.coordinator.uiLanguage == "de" ? "Gegenüberliegende Ecke" : "Opposite corner"
                    return
                }
                self.close()
                guard let rect = MapGeometry.corners(a,point,in:frame) else { model.feedback("Position not saved"); return }
                var settings = model.coordinator.settings
                settings.mapProfiles[key] = rect.offsetBy(dx:-frame.minX,dy:-frame.minY)
                model.coordinator.updateSettings(settings)
                model.feedback("Minimap saved")
            }
            surface.addSubview(clicks)
        }
        calibratingFrame = frame
        border.ignoresMouseEvents = !learn
        border.contentView = surface
        border.setFrame(frame,display:true)
        border.orderFrontRegardless()
        cancel = Task { [weak self] in
            try? await Task.sleep(for:.seconds(learn ? 10 : 5))
            if !Task.isCancelled { self?.close() }
        }
    }
}
