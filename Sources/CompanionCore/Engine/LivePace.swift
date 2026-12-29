import Foundation

/// User-defined full-game rates when the client cannot supply a comparison for this role.
/// A zero rate leaves that row unscored.
public struct PracticeRates: Equatable, Codable, Sendable {
    public var cs: Double = 0
    public var gold: Int = 0
    public init() {}
}

public struct LivePace: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        public let metric: String
        public let current: Int?
        public let target: Int?
        public let inFive: Int?
        public var gap: Int? {
            guard let current, let target else { return nil }
            return current - target
        }
    }

    public let title: String
    public let detail: String
    public let rows: [Row]

    /// A straight training line through a full-game rate, never a measured tier percentile.
    /// Personal readings instead interpolate between recorded checkpoints in the same game.
    static func make(_ snapshot: LiveGameSnapshot, queue: Int?, tier: TierPace?, catalog: ItemCatalog?,
                     records: [GameRecord], rates: [String: PracticeRates]) -> Self? {
        guard snapshot.isSummonersRift || snapshot.isPracticeTool,
              let seconds = snapshot.gameData?.gameTime, (1...86400).contains(seconds),
              let me = snapshot.me else { return nil }
        let role = me.position.flatMap(Role.init(livePosition:))
        let minutes = seconds / 60
        let actualCS = me.hasCreepScore && (0...10000).contains(me.scores.creepScore) ? me.scores.creepScore : nil
        let actualGold = FarmCheckpoint.gold(snapshot, me, catalog)
        let actualVision = me.hasWardScore && (0...10000).contains(me.scores.wardScore)
            ? Int(me.scores.wardScore.rounded(.down)) : nil
        var rows = [Row]()
        var title = "Your pace"
        var detail = "No next-tier data for this queue and role. You can set personal practice rates below."
        var cs: Double?, gold: Double?, vision: Double?
        if snapshot.isSummonersRift, let tier, tier.queue == queue, tier.role == role,
           tier.cs != nil || tier.gold != nil || tier.vision != nil {
            title = "\(tier.tier.capitalized) \(tier.role.rawValue.uppercased()) · linear pace"
            detail = (tier.sampleSize == nil ? "League averages · " : "Solo sample · ") + tier.label
            cs = tier.cs
            gold = tier.gold
            vision = tier.vision
        } else if let role, let practice = rates[role.rawValue],
                  (0.5...20).contains(practice.cs) || (25...1500).contains(practice.gold) {
            title = "Practice · \(role.rawValue.uppercased())"
            detail = "Your own per-minute goals. No next-tier rates available."
            cs = (0.5...20).contains(practice.cs) ? practice.cs : nil
            gold = (25...1500).contains(practice.gold) ? Double(practice.gold) : nil
        } else if let queue, snapshot.isSummonersRift, let role, (300...1200).contains(seconds) {
            let recent = records.reversed().filter { $0.queueID == queue && $0.role == role && !$0.isVoid }.prefix(20)
            let pairs = recent.compactMap { record -> (Double, Double)? in
                guard let cs = PersonalPace.reading(record, time: seconds, gold: false),
                      let gold = PersonalPace.reading(record, time: seconds, gold: true) else { return nil }
                guard (0...10000).contains(cs), (0...1_000_000).contains(gold) else { return nil }
                return (cs, gold)
            }
            if pairs.count >= 5 {
                title = "Your \(role.rawValue.uppercased()) · \(pairs.count) games"
                detail = "Your same-queue checkpoints, interpolated between recorded minutes."
                func mean(_ values: [Double]) -> Int { Int((values.reduce(0, +) / Double(values.count)).rounded()) }
                rows = [Row(metric: "CS", current: actualCS, target: mean(pairs.map(\.0)), inFive: nil),
                        Row(metric: "Gold ≈", current: actualGold, target: mean(pairs.map(\.1)), inFive: nil)]
            }
        }
        if rows.isEmpty {
            func append(_ name: String, _ reading: Int?, _ rate: Double?) {
                func line(_ time: Double) -> Int? {
                    guard let rate, (0...2500).contains(rate) else { return nil }
                    return Int((time * rate).rounded())
                }
                if reading != nil || rate != nil {
                    rows.append(Row(metric: name, current: reading, target: line(minutes), inFive: line(minutes + 5)))
                }
            }
            append("CS", actualCS, cs)
            append("Gold ≈", actualGold, gold)
            append("Vision", actualVision, vision)
        }
        return rows.isEmpty ? nil : Self(title: title, detail: detail, rows: rows)
    }
}

/// Show only what the scoreboard actually supplied. A spell name says nothing about readiness.
public struct MatchRow: Equatable, Sendable {
    public let champion: String
    public let role: String
    public let level: Int?
    public let spells: String
    public let kda: String?
    public let cs: Int?
    public let items: [Int]
    public let dead: Bool

    public init(_ player: Player) {
        champion = player.championName.isEmpty ? "Unknown" : player.championName
        role = player.position.flatMap(Role.init(livePosition:))?.rawValue.uppercased() ?? "—"
        level = (1...99).contains(player.level) ? player.level : nil
        spells = player.summonerSpellNames.filter { !$0.isEmpty }.prefix(2).joined(separator: " · ")
        let scores = player.scores
        kda = player.hasTakedowns && player.hasDeaths ? "\(scores.kills)/\(scores.deaths)/\(scores.assists)" : nil
        cs = player.hasCreepScore && scores.creepScore >= 0 ? scores.creepScore : nil
        items = player.items.prefix(7).map(\.itemID)
        dead = player.isDead
    }
}
