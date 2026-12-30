import Foundation

/// One user-selected point on the fixed gold button. Never guess where a
/// moving merchant is. Store only this local offset, not a series of clicks.
package struct ShopButton: Codable, Equatable, Sendable {
    private let size: CGSize
    private let offset: CGPoint
    private let aram: Bool

    package init?(point: CGPoint, in area: CGRect, aram: Bool) {
        guard area.contains(point), point.y <= area.minY + area.height / 4 else { return nil }
        size = area.size
        offset = CGPoint(x: point.x - area.minX, y: point.y - area.minY)
        self.aram = aram
    }

    package func matches(_ point: CGPoint, in area: CGRect, aram: Bool) -> Bool {
        guard self.aram == aram, abs(size.width - area.width) <= 2, abs(size.height - area.height) <= 2, area.contains(point) else { return false }
        // Click tolerance in AppKit points, independent of the Retina backing scale.
        return abs(point.x - area.minX - offset.x) <= 56 && abs(point.y - area.minY - offset.y) <= 16
    }
}
extension Settings {
    package func nearbyProfile(_ id: String) -> String {
        let keys = Set(goldProfiles.keys).union(mapProfiles.keys)
        guard !keys.contains(id) else { return id }
        func parts(_ name:String) -> [Substring] { name.split(separator:"_",maxSplits:3) }
        let p = parts(id)
        guard p.count == 4, let w = Int(p[1]), let h = Int(p[2]), (1...32768).contains(w), (1...32768).contains(h) else { return id }
        return keys.sorted().first { key in
            let q = parts(key)
            guard q.count == 4, p[0] == q[0], p[3] == q[3], let x = Int(q[1]), let y = Int(q[2]) else { return false }
            return (w-2...w+2).contains(x) && (h-2...h+2).contains(y)
        } ?? id
    }
}
