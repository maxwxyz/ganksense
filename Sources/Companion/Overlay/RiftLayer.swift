import SwiftUI
import CompanionCore

/// Schematic landmarks on Summoner's Rift. Never infer a champion's position from an event.
enum RiftLandmark {
    static let pit = CGPoint(x:0.33,y:0.30)
    static let dragon = CGPoint(x:0.67,y:0.70)
    static func location(_ name:String) -> CGPoint? {
        switch name {
        case "Dragon","DragonKill","Elder": dragon
        case "Baron","BaronKill","HordeKill","HeraldKill": pit
        default: nil
        }
    }
}

struct RiftLayer: View {
    let model:AppModel
    let size:CGSize
    private var c:Coordinator { model.coordinator }
    private var layers:Set<String> {
        let d = c.settings.desk
        let upcoming = c.buffReadings.contains { ["Dragon","Elder","Baron"].contains($0.label) && $0.seconds <= 60 }
        return d.mapLayers.filter { layer in
            let key = d.key(d.profile,"map-"+layer,second:false)
            guard let modes = d.routes[key], !modes.isEmpty else { return true }
            return modes.contains(model.hudMoment.rawValue) || (upcoming && modes.contains("epic"))
        }
    }
    private var time:Double { c.snapshot?.gameData?.gameTime ?? 0 }
    private func badge(_ title:String,_ p:CGPoint,_ color:Color,_ dy:CGFloat = 0) -> some View {
        Text(verbatim:title).font(.system(size:11,weight:.bold,design:.rounded)).monospacedDigit()
            .foregroundStyle(color).padding(2).background(.black.opacity(0.82),in:Capsule())
            .position(x:min(size.width-27,max(27,p.x*size.width)),y:min(size.height-9,max(9,p.y*size.height+dy)))
    }
    var body: some View {
        ZStack {
            if layers.contains("marks") {
                ForEach(c.mapBook.notes) { mark in
                    let age = Int(max(0,min(time-mark.time,86400)))
                    badge((mark.kind == .missing ? "?" : mark.kind.rawValue) + " \(age)s",mark.point,
                          mark.kind == .danger ? .red : .white)
                        .opacity(age > 45 ? 0.65 : 1)
                }
            }
            if layers.contains("boss") {
                ForEach(c.buffReadings.filter { $0.seconds > 0 },id:\.label) { reading in
                    if let p = RiftLandmark.location(reading.label),
                       reading.label != "Elder" || !c.buffReadings.contains(where:{$0.label == "Dragon"}) {
                        badge(String(reading.label.prefix(1)) + " " + reading.clock,p,.yellow)
                    }
                }
            }
            ForEach(c.campClocks) { entry in
                if let p = entry.point, entry.remaining(time) > 0 {
                    let seconds = entry.remaining(time)
                    if layers.contains("camp") {
                        badge(String(format:"%d:%02d",seconds/60,seconds%60),p,.white)
                    }
                    if layers.contains("pickup"), let crest = Crest(rawValue:entry.title) {
                        let left = RiftNotes().pickup(for:entry,at:time,window:c.settings.pickupSeconds)
                        if left > 0 {
                            badge("↓ " + String(format:"%d:%02d",left/60,left%60),p,crest == .red ? .orange : .cyan,-17)
                        }
                    }
                }
            }
            if layers.contains("vision"), let team = c.snapshot?.me?.team {
                let drake = c.buffReadings.first(where: { ["Dragon","Elder","Baron"].contains($0.label) })
                let upper = drake?.label == "Baron"
                let home = team == .order
                let spot = upper ? (home ? CGPoint(x:0.27,y:0.41) : CGPoint(x:0.43,y:0.27))
                                 : (home ? CGPoint(x:0.56,y:0.74) : CGPoint(x:0.73,y:0.60))
                badge("◇ ?",spot,.mint)
            }
        }.frame(width:size.width,height:size.height).allowsHitTesting(false)
    }
}

struct MapReview:View {
    let record:GameRecord
    let de:Bool
    @State private var minute = 0.0
    @State private var hidden = Set<String>()
    private typealias Entry = RiftNotes.Entry
    private var entries:[Entry] {
        var list = record.observations ?? []
        for death in record.deaths {
            let position = record.timeline?.deaths.min { abs($0.seconds-death.time) < abs($1.seconds-death.time) }
            var point:CGPoint?
            if let position, abs(position.seconds-death.time) < 3 {
                // Approximate map extent, SR, League match timeline positions, 16.x.
                let normalized = CGPoint(x:CGFloat(position.x)/15000,y:1-CGFloat(position.y)/15000)
                if (0...1).contains(normalized.x), (0...1).contains(normalized.y) { point = normalized }
            }
            list.append(Entry(title:"† " + (death.killer ?? "—"),point:point,time:death.time,duration:0))
        }
        for e in record.context?.events ?? [] {
            if let p = RiftLandmark.location(e.name) {
                list.append(Entry(title:e.name,point:p,time:e.time,duration:0))
            }
        }
        return list.filter { (0...86400).contains($0.time) }.sorted { $0.time < $1.time }
    }
    private func group(_ e:Entry) -> String {
        if e.title.hasPrefix("†") { return "†" }
        if e.title.hasSuffix("Kill") { return "Epic" }
        return ["JG","Ward","★"].contains(e.title) ? e.title : "…"
    }
    private func caption(_ e:Entry) -> String {
        String(format:"%d:%02d  ",Int(e.time)/60,Int(e.time)%60) + e.title
    }
    var body:some View {
        let list = entries
        let rows = list.filter { !hidden.contains(group($0)) }
        DisclosureGroup(de ? "Karte und Lesezeichen" : "Map and bookmarks") {
            HStack {
                ForEach(["†","JG","Ward","Epic","★","…"],id:\.self) { kind in
                    Button(kind) {
                        if hidden.contains(kind) { hidden.remove(kind) } else { hidden.insert(kind) }
                    }.opacity(hidden.contains(kind) ? 0.45 : 1)
                }
                Slider(value:$minute,in:0...max(1,list.last?.time ?? 1))
            }
            HStack {
                ZStack {
                    Color.teal.opacity(0.18)
                    Path { p in
                        p.move(to:.zero); p.addLine(to:CGPoint(x:195,y:195))
                        p.move(to:CGPoint(x:0,y:195)); p.addLine(to:CGPoint(x:195,y:0))
                    }.stroke(.white.opacity(0.24),lineWidth:5)
                    ForEach(rows) { row in
                        if let p = row.point, minute == 0 || abs(minute-row.time) < 45 {
                            Text(group(row)).font(.caption.bold()).foregroundStyle(.yellow)
                                .position(x:195*p.x,y:195*p.y)
                        }
                    }
                }.frame(width:195,height:195).clipped()
                ScrollView {
                    VStack(alignment:.leading) {
                        ForEach(rows) { row in
                            Button(caption(row)) { minute = row.time }.buttonStyle(.plain)
                                .foregroundStyle(abs(minute-row.time) < 1 ? Color.yellow : Color.white)
                        }
                    }
                }.frame(height:195)
            }
            Text(de ? "0 = alle · sonst ±45 s · † eigener Tod · Epic Spielereignis · Rest eigene Notizen" :
                       "0 = all · otherwise ±45s · † own death · Epic game event · others personal notes").font(.caption)
            ForEach(rows.filter { group($0) == "Epic" }) { objective in
                if let death = record.deaths.last(where:{ $0.time <= objective.time && $0.time >= objective.time-60 }) {
                    Text(caption(objective) + " · † −\(Int(objective.time-death.time))s").font(.callout)
                }
            }
        }
    }
}
