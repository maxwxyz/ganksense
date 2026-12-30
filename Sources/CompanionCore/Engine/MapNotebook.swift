import Foundation

/// Normalized coordinates use top-left origin, like the companion drawing.
package enum MapGeometry {
    package static func corners(_ a:CGPoint, _ b:CGPoint, in frame:CGRect) -> CGRect? {
        let r = CGRect(x:min(a.x,b.x),y:min(a.y,b.y),width:abs(a.x-b.x),height:abs(a.y-b.y))
        guard r.width >= 64, r.height >= 64, (0.8...1.25).contains(r.width/r.height),
              frame.contains(r), r.height <= frame.height*0.65 else { return nil }
        return r
    }

    package static func point(_ p:CGPoint, in r:CGRect) -> CGPoint? {
        guard r.width > 0, r.height > 0, r.contains(p) else { return nil }
        return CGPoint(x:(p.x-r.minX)/r.width,y:(r.maxY-p.y)/r.height)
    }

    /// UI estimate only. A preview border and two corners let the user
    /// replace it. The game files do not describe the rendered rectangle.
    package static func estimate(_ frame:CGRect, left:Bool, scale:Double) -> CGRect {
        let side = min(frame.width * 0.39, frame.height * (0.18 + 0.15 * min(max(scale,0),1)))
        return CGRect(x:left ? frame.minX : frame.maxX-side,y:frame.minY,width:side,height:side)
    }

    package static func zone(_ p:CGPoint) -> String {
        if p.x < 0.14 || p.y < 0.14 { return "Top" }
        if p.x > 0.86 || p.y > 0.86 { return "Bot" }
        if abs(p.x + p.y - 1) < 0.11 { return "Mid" }
        if abs(p.x - p.y) < 0.15 { return p.x < 0.5 ? "River ↑" : "River ↓" }
        return p.x+p.y < 1 ? "Jungle ↑" : "Jungle ↓"
    }
}

package struct MapBook: Equatable, Sendable {
    package enum Kind:String, CaseIterable, Sendable {
        case jungle = "JG", ward = "Ward", missing = "SS", danger = "!", need = "Vision", clear = "×"
    }
    package struct Note:Equatable, Sendable, Identifiable {
        package let id = UUID()
        package let kind:Kind
        package let point:CGPoint
        package let time:Double
        package var label:String { MapGeometry.zone(point) }
    }
    package private(set) var notes = [Note]()
    package init() {}
    package mutating func place(_ kind:Kind, point:CGPoint, now:Double) {
        guard (0...1).contains(point.x), (0...1).contains(point.y), (0...86400).contains(now) else { return }
        if kind == .clear { remove(near:point, kind:.ward); return }
        notes.removeAll { $0.kind == kind && (kind == .jungle || hypot($0.point.x-point.x,$0.point.y-point.y) < 0.045) }
        notes.append(Note(kind:kind, point:point,time:now))
        if notes.count > 16 { notes.removeFirst() }
    }
    package mutating func remove(near p:CGPoint, kind:Kind? = nil) {
        func d(_ n:Note) -> CGFloat { hypot(n.point.x-p.x,n.point.y-p.y) }
        if let n = notes.filter({ kind == nil || kind == $0.kind }).min(by:{ d($0)<d($1) }), d(n) < 0.1 {
            notes.removeAll { $0.id == n.id }
        }
    }
    package mutating func expire(now:Double, dead:Bool) {
        // Note retention only. These are not game ward or respawn timers.
        notes.removeAll {
            let age = now - $0.time
            return age < 0 || ($0.kind == .jungle && dead) ||
                age >= ($0.kind == .danger ? 8 : $0.kind == .missing ? 30 : 90)
        }
    }
}
