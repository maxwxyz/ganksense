import Foundation

/// A queue- and role-specific comparison. Rates must have explicit units in the response.
public struct TierPace: Equatable, Codable, Sendable {
    let queue: Int
    let role: Role
    let tier: String
    let cs: Double?
    let gold: Double?
    let cc: Double?
    let vision: Double?

    static func above(_ tier: String?) -> String? {
        let tiers = ["IRON", "BRONZE", "SILVER", "GOLD", "PLATINUM", "EMERALD", "DIAMOND",
                     "MASTER", "GRANDMASTER", "CHALLENGER"]
        guard let tier, let index = tiers.firstIndex(of: tier.uppercased()), index + 1 < tiers.count else { return nil }
        return tiers[index + 1]
    }

    var label: String { "\(tier.capitalized) \(role.rawValue.uppercased()) · \(queue == 420 ? "Solo/Duo" : "Flex")" }
}

public struct Performance: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        public let name: String
        public let current: String
        public let target: String?
    }
    public let reference: String
    public let rows: [Row]
    public let tip: String?

    /// Compare final rates with final rates. A missing metric is never zero and no rank is inferred.
    public static func review(_ record: GameRecord, history: [GameRecord]) -> Self? {
        guard !record.isVoid, let score = record.score, record.durationSec >= 300 else { return nil }
        let minutes = record.durationSec / 60
        let tier = record.tierPace.flatMap {
            $0.role == record.role && $0.queue == record.queueID ? $0 : nil
        }
        let prior = history.filter { $0.date < record.date && $0.id != record.id && $0.durationSec >= 300 }
        var rows = [Row]()
        var tips = [(Double, String)]()
        func add(_ name: String, _ amount: Int?, _ rate: Double?, _ key: (Scoreline) -> Int?, _ action: String) {
            guard let amount else { return }
            let actual = Double(amount) / minutes
            var target = rate
            if tier == nil {
                target = PersonalPace.baseline(prior, champion: record.champion, role: record.role) { game in
                    guard let score = game.score, let amount = key(score) else { return nil }
                    return Double(amount) * 60 / game.durationSec
                }?.average
            }
            func display(_ value: Double) -> String { String(format: name == "Gold" ? "%.0f" : "%.2f", value) }
            rows.append(.init(name: name, current: display(actual), target: target.map(display)))
            if let target, target > actual, target.isFinite, target <= 5000,
               display(target) != display(actual), !(record.role == .support && name == "CS") {
                let more = Int(((target - actual) * 10).rounded(.up))
                tips.append(((target - actual) / target, "Gap per 10 min · \(more) \(name). \(action)"))
            }
        }
        add("CS", score.cs, tier?.cs, { $0.cs }, record.role == .jungle
            ? "Review idle time between camps." : "Check the waves you missed on recalls.")
        add("Gold", score.goldEarned, tier?.gold, { $0.goldEarned }, "Review missed income before your first two purchases.")
        add("CC seconds", score.ccSeconds, tier?.cc, { $0.ccSeconds }, "Check whether your disables overlapped with allied CC.")
        add("Vision", score.vision, tier?.vision, { $0.vision }, "Review ward uptime around objectives.")
        let hasTargets = rows.contains { $0.target != nil }
        let reference = tier.map { "League client · " + $0.label } ??
            (hasTargets ? "Your prior games in this role" : "No comparison data yet")
        let tip = tips.max { $0.0 < $1.0 }?.1
        return Self(reference: reference, rows: rows, tip: tip)
    }

    /// The live API has spendable gold, not gold earned or CC time. Never compare the wallet
    /// to a full-game gold rate. Use a matched opponent for CS when rank averages are missing.
    static func live(_ snapshot: LiveGameSnapshot, target: TierPace?) -> String? {
        guard let me = snapshot.me, me.hasCreepScore, let seconds = snapshot.gameData?.gameTime,
              seconds >= 180, let role = me.position.flatMap(Role.init(livePosition:)),
              snapshot.isSummonersRift else { return nil }
        if let target, target.role == role, let cs = target.cs {
            return String(format: "%@ · %.1f CS/min game avg", target.label, cs)
        }
        let opponents = snapshot.enemies.filter { $0.position.flatMap(Role.init(livePosition:)) == role }
        guard opponents.count == 1, let enemy = opponents.first, enemy.hasCreepScore,
              (0...10000).contains(enemy.scores.creepScore), (0...10000).contains(me.scores.creepScore) else { return nil }
        let gap = me.scores.creepScore - enemy.scores.creepScore
        return "vs \(enemy.championName) · \(gap > 0 ? "+" : "")\(gap) CS"
    }
}
