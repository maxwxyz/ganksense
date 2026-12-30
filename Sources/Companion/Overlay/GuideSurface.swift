import SwiftUI
import AppKit
import CompanionCore

extension AppModel {
    func guideCards(_ tft:Bool) -> [GuideCard] {
        if tft { return tftReference.guides(de:coordinator.uiLanguage == "de") }
        return coordinator.leagueGuides()
    }
    func companionRows() -> [OverlayModule] {
        let c = coordinator
        let d = c.settings.desk
        guard !tftSession.active, c.liveStatus == .connected, c.snapshot != nil else { return [] }
        let mode = companionTabHeld ? "tab" : hudMoment.rawValue
        return OverlayModule.ordered(c.settings.riftOrder).filter { card in
            card != .jungler && d.visible(d.profile,card.rawValue,mode,second:true) && mirrorHUD.available(card)
        }
    }

    func guideRows(_ tft:Bool,second:Bool) -> [GuideRow] {
        let c = coordinator
        let desk = c.settings.desk
        let profile = tft ? "tft" : desk.profile
        let prefix = desk.key(profile,"",second:second)
        guard desk.routes.contains(where:{ $0.key.hasPrefix(prefix) && !$0.value.isEmpty }) else { return [] }
        var moments = Set<String>()
        if tft {
            let ref = tftReference
            moments.insert(["collapsed","board","items","plan","formation"][min(4,max(0,ref.book.page))])
            if ref.toolsOpen { moments.insert("tools") }
            moments.insert(["early","mid","late"][max(0,min(2,ref.table.phase))])
        } else {
            if c.phase == .client(.champSelect) { moments.insert("draft") }
            else if c.snapshot != nil {
                moments.insert(second && companionTabHeld ? "tab" : hudMoment.rawValue)
                if c.buffReadings.contains(where:{["Dragon","Baron","Elder"].contains($0.label) && $0.seconds <= 60}) { moments.insert("epic") }
            } else if c.phase == .inGame { moments.insert("loading") }
            else { return [] }
        }
        let rows = guideCards(tft).compactMap { card -> GuideRow? in
            guard !card.lines.isEmpty, moments.contains(where:{ desk.visible(profile,card.id,$0,second:second) }) else { return nil }
            let key = prefix+card.id
            return GuideRow(card:card,placement:desk.positions[key],opacity:desk.styles[key] ?? 0.9,
                compact:desk.styles[key+"/compact"] == 1,rank:desk.styles[key+"/rank"] ?? 50)
        }
        return rows.sorted { ($0.rank,$0.id) < ($1.rank,$1.id) }
    }
}

struct GuideRow:Identifiable,Equatable {
    let card:GuideCard
    let placement:HUDPlacement?
    let opacity:Double
    let compact:Bool
    let rank:Double
    var id:String { card.id }
}

struct GuideTile:View {
    let row:GuideRow
    var body:some View {
        let factor = row.placement?.factor ?? 1
        VStack(alignment:.leading,spacing:4) {
            Text(row.card.title).font(.system(size:14*factor,weight:.bold)).foregroundStyle(.yellow)
            let lines = row.compact ? Array(row.card.lines.prefix(2)) : row.card.lines
            ForEach(lines.indices,id:\.self) { i in
                Text(verbatim:lines[i]).font(.system(size:12*factor)).foregroundStyle(.white).fixedSize(horizontal:false,vertical:true)
            }
        }.padding(9).frame(maxWidth:.infinity,alignment:.leading)
            .background(LeagueTheme.navyDeep.opacity(row.opacity),in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).stroke(.teal.opacity(0.5)))
    }
}

/// One mouse-transparent window per card. Measure the rendered contents before
/// placing it, and notify the editor of collisions rather than dropping a card.
@MainActor final class GuideSurface {
    private var panels = [String:GamePanel]()
    private var last = [String:GuideRow]()
    private var sizes = [String:CGSize]()
    func hide() {
        for p in panels.values where p.isVisible { p.orderOut(nil) }
    }
    func show(_ model:AppModel,tft:Bool,in frame:CGRect) {
        let rows = model.guideRows(tft,second:false)
        let area = frame.insetBy(dx:12,dy:36)
        let keys = Set(rows.map(\.id))
        for (key,p) in panels where !keys.contains(key) && p.isVisible { p.orderOut(nil) }
        var used = [CGRect]()
        var conflicts = [String]()
        for row in rows {
            let key = row.id
            let p = panels[key] ?? GamePanel(contentRect:.zero,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:true)
            if panels[key] == nil { p.configureGamePanel(); panels[key] = p }
            if last[key] != row {
                let width = 224*(row.placement?.factor ?? 1)
                let host = NSHostingView(rootView:GuideTile(row:row).frame(width:width).fixedSize())
                sizes[key] = host.fittingSize
                host.sizingOptions = []
                p.contentView = host
                last[key] = row
            }
            guard let size = sizes[key], size.width > 0 else { continue }
            var rect = CGRect(origin:CGPoint(x:area.minX+min(290,area.width/4),y:area.maxY-size.height),size:size)
            if let placement = row.placement { rect.origin = placement.origin(in:area,size:size) }
            else {
                var column = rect.minX
                var edge = rect.maxX
                for _ in 0...used.count {
                    guard let block = used.first(where:{ $0.intersects(rect) }) else { break }
                    edge = max(edge,block.maxX)
                    rect.origin.y = block.minY-size.height-6
                    if rect.minY < area.minY {
                        column = edge+6
                        rect.origin = CGPoint(x:column,y:area.maxY-size.height)
                    }
                }
            }
            if !area.contains(rect) || used.contains(where:{$0.intersects(rect)}) {
                conflicts.append(row.card.title)
                rect.origin.x = max(area.minX,min(rect.minX,area.maxX-size.width))
                rect.origin.y = max(area.minY,min(rect.minY,area.maxY-size.height))
            }
            used.append(rect)
            if p.frame != rect { p.setFrame(rect,display:true) }
            p.orderFrontRegardless()
        }
        if model.guideCollisions != conflicts { model.guideCollisions = conflicts }
    }
}

struct GuideChoices:View {
    let model:AppModel
    var tft = false
    @State private var selected = ""
    @State private var second = false
    @State private var undo:CompanionCore.Settings?
    private var c:Coordinator { model.coordinator }
    private var desk:DeskLayout { c.settings.desk }
    private var profile:String { tft ? "tft" : desk.profile }
    private func t(_ en:String,_ de:String)->String { c.uiLanguage == "de" ? de : en }
    private func edit(_ body:(inout DeskLayout)->Void) {
        var settings = c.settings
        undo = settings
        body(&settings.desk)
        c.updateSettings(settings)
    }
    private func flag(_ get:@escaping ()->Bool,_ change:@escaping (inout DeskLayout,Bool)->Void)->Binding<Bool> {
        Binding(get:get,set:{ b in edit { change(&$0,b) } })
    }
    private func placement(_ key:String,_ field:WritableKeyPath<HUDPlacement,Double>) -> Binding<Double> {
        Binding(get:{ (desk.positions[key] ?? HUDPlacement(x:0.25,y:0.85))[keyPath:field] },
            set:{ value in edit { $0.positions[key,default:HUDPlacement(x:0.25,y:0.85)][keyPath:field] = value } })
    }
    private func style(_ key:String,_ fallback:Double) -> Binding<Double> {
        Binding(get:{ desk.styles[key] ?? fallback },set:{ value in edit { $0.styles[key] = value } })
    }
    var body:some View {
        let cards = model.guideCards(tft)
        let id = cards.contains(where:{$0.id == selected}) ? selected : cards.first?.id ?? ""
        let key = desk.key(profile,id,second:second)
        VStack(alignment:.leading,spacing:8) {
            if tft {
                Text("Board · " + HUDKeys.label(("TFT board",5),c.settings))
                Toggle(t("In-game gear","Zahnrad im Spiel"),isOn:model.setting(\.desk.tftGear))
                Picker("Phase",selection:Binding(get:{model.tftReference.table.phase},set:{model.tftReference.table.phase = $0})) {
                    Text(t("Early","Früh")).tag(0); Text(t("Mid","Mitte")).tag(1); Text(t("Late","Spät")).tag(2)
                }.pickerStyle(.segmented)
            } else {
                Toggle(t("Auto role","Rolle automatisch"),isOn:model.setting(\.desk.autoRole))
                Picker(t("Profile","Profil"),selection:Binding(get:{desk.profile},set:{ role in
                    var s = c.settings
                    undo = s
                    s.desk.autoRole = false
                    s.loadProfile(role)
                    c.updateSettings(s)
                })) {
                    Text("LoL").tag("league")
                    ForEach(Role.allCases,id:\.rawValue) { Text($0.rawValue.uppercased()).tag($0.rawValue) }
                }
            }
            Toggle(t("Focus","Fokus"),isOn:flag({desk.focus.contains(profile)}) { d,v in
                if v { d.focus.insert(profile) } else { d.focus.remove(profile) }
            })
            if !tft {
                DisclosureGroup(t("Companion cards","Karten am Zweitmonitor")) {
                    CompanionChoices(model:model)
                }
                DisclosureGroup(t("HUD in focus","HUD im Fokus")) {
                    ForEach(OverlayModule.allCases,id:\.self) { m in focus(m.rawValue,m.title) }
                }
            }
            Picker(t("Guide","Hinweis"),selection:Binding(get:{id},set:{selected = $0})) {
                ForEach(cards) { Text($0.title).tag($0.id) }
            }
            focus(id,t("Include in focus","Im Fokus anzeigen"))
            Picker(t("Display","Anzeige"),selection:$second) {
                Text(t("Game","Spiel")).tag(false)
                Text("Companion").tag(true)
            }.pickerStyle(.segmented)
            let moments = tft ? ["always","early","mid","late","tools","collapsed","board","items","plan","formation"] :
                               ["always","start","alive","tab","shop","dead","epic","draft","loading"]
            LazyVGrid(columns:[GridItem(.adaptive(minimum:112))],alignment:.leading) {
                ForEach(moments.filter{ !(!second && ["draft","loading"].contains($0)) },id:\.self) { m in
                    Toggle(label(m),isOn:flag({desk.routes[key]?.contains(m) == true}) { d,on in
                        d.set(profile,id,m,second:second,enabled:on)
                    })
                }
            }
            Toggle(t("Compact","Kompakt"),isOn:flag({desk.styles[key+"/compact"] == 1}) { d,v in
                d.styles[key+"/compact"] = v ? 1 : 0
            })
            Slider(value:style(key+"/rank",50),in:0...100,step:1) { Text(t("Order","Reihenfolge")) }
            Slider(value:style(key,0.9),in:0.35...1) { Text(t("Opacity","Deckkraft")) }
            Slider(value:placement(key,\.scale),in:0.92...1.6) { Text(t("Size","Größe")) }
            if !second {
                Slider(value:placement(key,\.x),in:0...1) { Text("↔") }
                Slider(value:placement(key,\.y),in:0...1) { Text("↕") }
            }
            if !model.guideCollisions.isEmpty {
                Text(t("Overlap · ","Überlappung · ")+model.guideCollisions.joined(separator:", ")).foregroundStyle(.orange)
            }
            HStack {
                Button(t("Reset card","Zurücksetzen")) {
                    edit { d in
                        d.positions[key] = nil; d.routes[key] = nil
                        for path in [key,key+"/rank",key+"/compact"] { d.styles[path] = nil }
                    }
                }
                Button(t("Undo","Rückgängig")) {
                    if let undo {
                        var s = c.settings
                        s.loadProfile(undo.desk.profile)
                        s.desk = undo.desk
                        c.updateSettings(s)
                        self.undo = nil
                    }
                }.disabled(undo == nil)
            }
            if let card = cards.first(where:{$0.id == id}), !card.lines.isEmpty {
                GuideTile(row:GuideRow(card:card,placement:nil,opacity:1,compact:false,rank:0))
            } else { Text(t("Waiting for data","Wartet auf Daten")).font(.caption) }
        }.font(.callout).controlSize(.small).toggleStyle(.checkbox)
    }
    private func focus(_ id:String,_ name:String) -> some View {
        Toggle(name,isOn:flag({desk.focusCards[profile]?.contains(id) == true}) { d,v in
            if v { d.focusCards[profile,default:[]].insert(id) } else { d.focusCards[profile]?.remove(id) }
        })
    }
    private func label(_ mode:String)->String {
        let labels = ["always":"Immer","start":"Start","alive":"Lane","tab":"Tab","shop":"Shop","dead":"Tod",
            "epic":"Ziel ≤ 60s","tools":"Menü","collapsed":"Kompakt","early":"Früh","mid":"Mitte","late":"Spät",
            "draft":"Auswahl","loading":"Laden"]
        return t(mode == "alive" ? "Lane" : mode.capitalized, labels[mode] ?? mode.capitalized)
    }
}

private struct CompanionChoices:View {
    let model:AppModel
    @State private var when = "always"
    var body:some View {
        let c = model.coordinator
        let d = c.settings.desk
        Picker(c.uiLanguage == "de" ? "Ansicht" : "View",selection:$when) {
            ForEach(["always","alive","tab","shop","dead","start"],id:\.self) { Text($0.capitalized).tag($0) }
        }
        ForEach(OverlayModule.allCases.filter{$0 != .jungler},id:\.self) { module in
            let key = d.key(d.profile,module.rawValue,second:true)
            Toggle(LocalizedStringKey(module.title),isOn:Binding(get:{d.routes[key]?.contains(when) == true},set:{ value in
                var s = c.settings
                s.desk.set(d.profile,module.rawValue,when,second:true,enabled:value)
                c.updateSettings(s)
            }))
        }
    }
}
