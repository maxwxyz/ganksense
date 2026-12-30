import Foundation

/// Local match history only. History order, game identity and sample size
/// matter more than an incomplete pair of season counters.
package struct ScoutRecent: Equatable, Sendable {
    package let results: [Bool]
    package let championWins: Int
    package let championGames: Int

    package init?(_ games: [MatchSummary], champion: Int) {
        var seen = Set<Int>()
        let eligible = games.sorted { $0.start > $1.start }.filter {
            !$0.remake && ScoutFlags.riftQueues.contains($0.queueId) && $0.gameId > 0 && seen.insert($0.gameId).inserted
        }.prefix(20)
        guard !eligible.isEmpty else { return nil }
        results = eligible.map(\.win)
        let same = eligible.filter { champion > 0 && $0.championKey == champion }
        championGames = same.count
        championWins = same.filter(\.win).count
    }

    package var streak: ScoutFlag? {
        guard let last = results.first else { return nil }
        return .streak(won:last,count:results.prefix { $0 == last }.count)
    }
    package var strip: String { results.prefix(10).map { $0 ? "W" : "L" }.joined() }
    package func summary(limit:Int) -> String {
        guard limit > 0 else { return "—" }
        let series = results.prefix(limit)
        let percentage = Int((Double(series.filter { $0 }.count) * 100 / Double(series.count)).rounded())
        return "\(series.count) · \(percentage)%"
    }
    package var rates: String {
        var line = summary(limit:10)
        if results.count > 10 { line += " / " + summary(limit:20) }
        if championGames > 0 {
            let percent = Int((Double(championWins) * 100 / Double(championGames)).rounded())
            line += " · Champ \(percent)% (\(championGames))"
        }
        return line
    }
}

extension LiveGameSnapshot {
    package func focus(_ player:Player) -> Bool {
        guard let me else { return false }
        if me == player { return true }
        guard !isHowlingAbyss, player.team != me.team, player.team != .unknown,
              let role = me.position.flatMap(Role.init(livePosition:)) else { return false }
        return player.position.flatMap(Role.init(livePosition:)) == role &&
            enemies.filter { $0.position.flatMap(Role.init(livePosition:)) == role }.count == 1
    }
}

extension ScoutBoard {
    /// Only fill an absent field with an already visible Live Client identity.
    /// Require known teams, a unique champion and matching role. Never query
    /// another service to reveal an intentionally hidden player.
    package func visibleRoster(_ snapshot: LiveGameSnapshot?, catalog: ChampionCatalog?) -> Self {
        guard let snapshot, let me = snapshot.me, let catalog,
              teams.count == 2, teams[0].players.contains(where: \.isMe) else { return self }
        var result = self
        for t in teams.indices {
            let team = t == 0 ? [me] + snapshot.allies : snapshot.enemies
            for i in teams[t].players.indices {
                let row = teams[t].players[i]
                guard row.gameName.isEmpty, row.championKey > 0,
                      teams[t].players.filter({ $0.championKey == row.championKey }).count == 1 else { continue }
                let possible = team.filter {
                    !$0.isBot && catalog.champion(id:$0.championID)?.key == row.championKey &&
                    (row.isMe ? $0 == me : $0 != me)
                }
                guard possible.count == 1, let live = possible.first else { continue }
                if let role = row.position.flatMap(Role.init(lcuPosition:)),
                   let other = live.position.flatMap(Role.init(livePosition:)), role != other { continue }
                let parts = live.riotId?.split(separator:"#",maxSplits:1).map(String.init) ?? []
                let visible = [live.riotIdGameName,parts.first,live.summonerName].compactMap { $0?.trimmingCharacters(in:.whitespacesAndNewlines) }
                guard let name = visible.first(where: { !$0.isEmpty }) else { continue }
                result.teams[t].players[i].gameName = name
                result.teams[t].players[i].tagLine = live.riotIdTagLine ?? (parts.count == 2 ? parts[1] : "")
            }
        }
        return result
    }
}
