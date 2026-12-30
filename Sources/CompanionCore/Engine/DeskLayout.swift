import Foundation

/// A route is specific to one game/role, one display and one module.
/// Unknown keys can safely survive downgrades.
package struct DeskLayout: Codable, Equatable, Sendable {
    package var routes = [String:Set<String>]()
    package var positions = [String:HUDPlacement]()
    package var styles = [String:Double]()
    package var focusCards = [String:Set<String>]()
    package var focus = Set<String>()
    package var manualRole = ""
    package var autoRole = true
    package var profile = "league"
    package var saved = [String:RoleCards]()
    package var mapLayers = Set(["marks","boss","pickup","camp"])
    package var durations = [String:Int]()
    package var remember = false
    package var manualMapOnly = false
    package var tftGear = true
    package var tftPhase = "Late"
    package var tftEdge = true
    package var tftDisplay = true
    package var reviewMap = true
    package init() {}

    package struct RoleCards: Codable,Equatable,Sendable {
        let pins: Set<OverlayModule>
        let choices: [String:Bool]
        let rails: [String:OverlayRail]
        let preset: OverlayPreset
        let order: [OverlayModule]
        let gold, jungle: Bool
    }

    package func key(_ profile:String,_ name:String, second:Bool) -> String {
        profile + (second ? "/desk/" : "/game/") + name
    }

    package func visible(_ profile:String, _ name:String, _ moment:String, second:Bool) -> Bool {
        let path = key(profile,name,second:second)
        if focus.contains(profile), !(focusCards[profile] ?? []).contains(name) { return false }
        let enabled = routes[path] ?? []
        return enabled.contains(moment) || enabled.contains("always")
    }

    package mutating func set(_ profile:String,_ name:String,_ moment:String,second:Bool,enabled:Bool) {
        let path = key(profile,name,second:second)
        if enabled { routes[path,default:[]].insert(moment) }
        else { routes[path]?.remove(moment) }
    }
}

extension Settings {
    package mutating func loadProfile(_ next:String) {
        guard desk.profile != next else { return }
        let current = DeskLayout.RoleCards(pins:persistentCards, choices:cardMoments, rails:riftRails,
            preset:overlayPreset,order:riftOrder,gold:showGoldLead,jungle:showJunglerLine)
        desk.saved[desk.profile] = current
        let value = desk.saved[next] ?? desk.saved["league"] ?? current
        desk.profile = next
        persistentCards = value.pins
        cardMoments = value.choices
        riftRails = value.rails
        overlayPreset = value.preset
        riftOrder = value.order
        showGoldLead = value.gold
        showJunglerLine = value.jungle
    }
}

package struct RiftNotes: Equatable, Sendable {
    package struct Entry: Identifiable, Codable, Equatable, Sendable {
        package var id = UUID()
        package var title: String
        package var point: CGPoint?
        package var time: Double
        package var duration: Int
        package var picked:Bool?
        package init(title:String, point:CGPoint?, time:Double, duration:Int) {
            self.title = title
            self.point = point
            self.time = time
            self.duration = duration
        }
        package func remaining(_ now:Double) -> Int {
            guard now.isFinite, time.isFinite, now >= time, duration > 0 else { return 0 }
            return Int(min(3600,max(0,ceil(time + Double(duration) - now))))
        }
    }
    package private(set) var clocks = [Entry]()
    package private(set) var history = [Entry]()
    package init() {}
    package mutating func mark(_ title:String, at point:CGPoint?, time:Double, duration:Int = 0, save:Bool = true) {
        guard (0...86400).contains(time), !title.isEmpty else { return }
        if let point, !(0...1).contains(point.x) || !(0...1).contains(point.y) { return }
        let row = Entry(title:title,point:point,time:time,duration:duration)
        if save {
            history.append(row)
            if history.count > 500 { history.removeFirst() }
        }
        if duration > 0, let point {
            erase(near:point)
            clocks = active(at:time)
            clocks.append(row)
        }
    }
    package func pickup(for entry:Entry,at time:Double,window:Int) -> Int {
        guard entry.picked != true, Crest(rawValue:entry.title) != nil, entry.remaining(time) > 0 else { return 0 }
        return max(0,Int(ceil(entry.time + Double(window) - time)))
    }
    package mutating func collect(_ title:String) {
        if let index = clocks.lastIndex(where: { $0.title == title && $0.picked != true }) {
            clocks[index].picked = true
        }
    }
    package mutating func erase(near point:CGPoint) {
        clocks.removeAll {
            guard let p = $0.point else { return true }
            return hypot(point.x-p.x,point.y-p.y) < 0.06
        }
    }
    package func active(at time:Double) -> [Entry] { clocks.filter { $0.remaining(time) > 0 } }
}
