import Foundation

/// A card can follow the preferred anchor, use the other edge, or use a fixed default side.
public enum OverlayRail: String, Codable, CaseIterable, Sendable {
    case automatic, main, opposite
}

extension OverlayModule {
    public static func cards(forARAM aram: Bool, order: [Self]) -> [Self] {
        ordered(order).filter { aram ? $0 != .vision && $0 != .jungler && $0 != .goal && $0 != .timers && $0 != .pace : $0 != .augments }
    }

    /// The physical side depends on the card, never on a neighbour, row count or game moment.
    /// Main / Opposite overrides are still relative to the user's chosen anchor.
    package func automaticRail(anchor: OverlayAnchor) -> OverlayRail {
        let right: Bool
        switch self {
        case .nextBuy, .jungler, .goal, .defense, .spells, .timers: right = true
        case .spike: return .main
        case .vision, .pace, .insights, .shopping, .damage, .gold, .coaching, .augments: right = false
        }
        return right == (anchor != .leftUpper) ? .main : .opposite
    }

    /// The same set is used to size every moment of a snapshot. A shop or
    /// scoreboard transition should only change which of these rows are drawn.
    package static func layoutReference(preset: OverlayPreset, pinned: Set<Self>, available: Set<Self>) -> Set<Self> {
        let moments: [OverlayMoment] = [.tab, .dead, .shop]
        let candidates = moments.reduce(pinned) { $0.union($1.modules(preset)) }
        return candidates.union([.goal, .spike, .jungler, .nextBuy, .vision, .timers]).intersection(available)
    }

    /// Upper bounds including the inter-card gap at 1x. The comparison can add a second item-value row.
    fileprivate var height: CGFloat {
        switch self {
        case .coaching: 98
        case .pace: 116
        case .spells: 140
        case .insights: 118
        case .timers: 198
        case .vision: 266
        case .goal: 44
        case .jungler: 64
        case .nextBuy: 210
        case .shopping: 114
        case .augments: 156
        case .damage: 152
        case .defense: 172
        case .spike: 64
        case .gold: 122
        }
    }
}

extension LaneGuide {
    /// Reserve the role's two focus lines through death. The guidance hides
    /// while dead, but the shop and respawn views should retain the same scale.
    package var overlayHeight: CGFloat {
        var height = 78 + (roleLine == nil ? 0 : 18)
        if roleLine != nil || focus != nil { height += 36 }
        height += notes.count * 20
        if !wards.isEmpty {
            height += 28 + wards.count * 20 + (controlWard == nil ? 0 : 36)
        }
        return CGFloat(height)
    }
}

/// Click-through window bounds in AppKit's bottom-left coordinate system.
/// Size from the reference layout. Only visible cards occupy window space.
public struct OverlayRails: Equatable, Sendable {
    public struct Stack: Equatable, Sendable {
        public var cards: [OverlayModule] = []
        public var anchor: OverlayAnchor = .rightUpper
        public var frame: CGRect = .zero
        public var scale: CGFloat = 1
        fileprivate var height: CGFloat = 0

        fileprivate mutating func place(in screen: CGRect, scale: CGFloat, width: CGFloat, padding: CGFloat, referenceHeight: CGFloat) {
            self.scale = scale
            guard height > 0 else { return }
            let margin = min(16, 0.02 * screen.width, 0.06 * screen.height)
            // Keep space below the kill feed and above the portrait strip and minimap.
            let left = anchor == .leftUpper
            let centered = anchor == .topCenter
            // On dense layouts let right-side cards extend upward before shrinking
            // both edges. Keep the lower right clear for the minimap.
            let rightTop = max(0.14 * screen.height, min(0.28 * screen.height, 0.60 * screen.height - referenceHeight * scale))
            let top = screen.maxY - (left || centered ? margin : rightTop)
            let bottom = screen.maxY - (left || centered ? 0.74 : 0.60) * screen.height
            let pad = padding * scale
            let w = (width + 2 * padding) * scale
            let h = height * scale + 2 * pad
            let x = centered ? screen.midX - w / 2 : left ? screen.minX + margin - pad : screen.maxX - margin - w + pad
            // Grow or collapse downwards from a stable origin, also on Right Middle.
            let middleTop = min(bottom + referenceHeight * scale, screen.midY + referenceHeight * scale / 2)
            let y = (anchor == .rightMiddle ? middleTop : top) - h + pad
            frame = CGRect(x: max(screen.minX, min(x, screen.maxX - w)),
                           y: max(screen.minY, min(y, screen.maxY - h)), width: w, height: h)
        }
    }

    package private(set) var overflow = [OverlayModule:HUDPlacement]()
    package private(set) var unplaced = Set<OverlayModule>()
    public private(set) var main = Stack()
    public private(set) var opposite = Stack()

    public init() {}

    public init(cards: [OverlayModule], placements: [String: OverlayRail], anchor: OverlayAnchor,
                visible: CGRect, requestedScale: CGFloat, width: CGFloat, padding: CGFloat,
                scoreboard: Bool, timer: Bool, exactScale: CGFloat? = nil,
                heights: [OverlayModule: CGFloat] = [:], reference: Set<OverlayModule>? = nil, readable: Bool = false,
                minimapLeft: Bool = false, hudSize: CGFloat = 1, safeTop: CGFloat = 0) {
        guard visible.width > 0, visible.height > 0, width > 0, padding >= 0 else { return }
        let scale = min(max(requestedScale, 0.6), 4.8)
        func onMain(_ card: OverlayModule) -> Bool {
            let assignment = placements[card.rawValue] ?? .automatic
            return (assignment == .automatic ? card.automaticRail(anchor: anchor) : assignment) == .main
        }
        func height(_ card: OverlayModule) -> CGFloat {
            guard let value = heights[card], value.isFinite, value > 0 else { return card.height }
            return value
        }
        main.cards = cards.filter(onMain)
        opposite.cards = cards.filter { !onMain($0) }
        let countdown: CGFloat = timer ? 44 : 0
        main.height = main.cards.reduce(countdown) { $0 + height($1) }
        opposite.height = opposite.cards.reduce(0) { $0 + height($1) }

        // Include transient alerts even if the caller omitted one. Iterate in
        // declaration order so a change of display order never affects rounding.
        let sizing = (reference ?? []).union(cards)
        var a = countdown, b: CGFloat = 0
        for card in OverlayModule.allCases where sizing.contains(card) {
            if onMain(card) { a += height(card) } else { b += height(card) }
        }
        let reserveScoreboard = reference != nil || scoreboard
        let fixedRight = sizing.contains {
            ($0 == .nextBuy || $0 == .jungler) && (placements[$0.rawValue] ?? .automatic) == .automatic
        }
        let needsSide = scoreboard || b > 0 || fixedRight
        main.anchor = needsSide && anchor == .topCenter ? .rightUpper : anchor
        opposite.anchor = anchor == .leftUpper ? .rightUpper : .leftUpper
        let margin = min(16, 0.02 * visible.width, 0.06 * visible.height)
        let half = visible.width / 2
        let gutter = max(half - 0.52 * visible.height, min(0.28 * visible.width, 160))
        let usable = reserveScoreboard ? gutter : half
        let widthLimit = min(half / (width + 2 * padding), max(1, usable - margin) / (width + padding))
        let requested = min(scale, widthLimit)
        let tall = 0.74 * visible.height - margin
        let short = 0.46 * visible.height
        let mainRoom = main.anchor == .leftUpper || (main.anchor == .topCenter && !reserveScoreboard) ? tall : short
        let otherRoom = opposite.anchor == .leftUpper ? tall : short
        let load = max(a / mainRoom, b / otherRoom)
        if readable {
            // Fixed scale across moments. Reserve space for target, chat and minimap.
            let k = max(11.0 / 12, min(exactScale ?? requested, 1.6))
            let pad = padding * k
            func fit(_ stack: inout Stack, overhead: CGFloat) {
                let left = stack.anchor == .leftUpper
                let center = stack.anchor == .topCenter
                let map = !center && left == minimapLeft
                let top = max(safeTop + margin, visible.height * 0.14)
                let bottom = visible.height * (map ? max(0.42, 0.42 * min(1.3, hudSize)) : 0.42)
                let budget = max(0, (visible.height - bottom - top) / k - overhead)
                var used: CGFloat = 0
                // Keep the selected jungle line on its chosen side when a tall
                // timer table would otherwise occupy its last few points.
                var reserve = stack.cards.contains(.jungler) && height(.jungler) <= budget ? height(.jungler) : 0
                stack.cards = stack.cards.filter { card in
                    if card == .jungler { reserve = 0 }
                    guard used + height(card) + reserve <= budget else { return false }
                    used += height(card)
                    return true
                }
                stack.scale = k
                guard !stack.cards.isEmpty else { stack.frame = .zero; return }
                let w = min(visible.width / 2, (width + 2 * padding) * k)
                let h = (used + overhead) * k + 2 * pad
                let x = center ? visible.midX - w / 2 : left ? visible.minX + margin - pad : visible.maxX - w - margin + pad
                stack.frame = CGRect(x: x, y: visible.maxY - top - h + pad, width: w, height: h)
            }
            fit(&main, overhead: countdown)
            fit(&opposite, overhead: 0)
            // Preserve both edge stacks. Flow surplus cards into independent inner columns.
            let outer = Set(main.cards + opposite.cards)
            let stride = (width + padding*2)*k
            let columns = max(0,Int((visible.width - 2*margin)/stride)-2)
            var cursor = Array(repeating:max(safeTop+margin,visible.height*0.14),count:columns)
            let space = CGRect(origin:.zero,size:visible.size)
            for card in cards where !outer.contains(card) {
                let left = onMain(card) ? main.anchor == .leftUpper : opposite.anchor == .leftUpper
                let h = height(card)*k
                let sequence = left ? Array(cursor.indices) : Array(cursor.indices.reversed())
                guard let i = sequence.first(where:{ cursor[$0]+h <= visible.height*0.78 }) else {
                    unplaced.insert(card)
                    continue
                }
                var home = HUDPlacement(x:0,y:0,scale:k)
                home.move(to:CGPoint(x:margin+CGFloat(i+1)*stride+pad,y:cursor[i]),area:space,
                          size:CGSize(width:width*k,height:h))
                overflow[card] = home
                cursor[i] += h + 6
            }
            return
        }
        let shared = exactScale ?? (load > 0 ? min(requested, 1 / load) : requested)
        main.place(in: visible, scale: shared, width: width, padding: padding, referenceHeight: a)
        opposite.place(in: visible, scale: shared, width: width, padding: padding, referenceHeight: b)
    }
}
