import Foundation
import Testing
@testable import CompanionCore

struct Preview13Tests {
    @Test func zeroLossPlaceholdersAreNotSeasonPercentages() {
        let rank = ScoutRank(tier:"GOLD", wins:53, losses:0)
        #expect(rank.winRatePercent == nil)
        #expect(ScoutRank(tier:"GOLD", wins:30, losses:20).winRatePercent == 60)
    }

    @Test func deathRetainsRespawnInACrowdedLayout() {
        let result = OverlayMoment.dead.cards(preset:.standard,ordered:[.goal,.nextBuy,.damage,.spells,.insights],
            pins:[], available:Set(OverlayModule.allCases),
            custom:["dead.goal":true,"dead.nextBuy":true,"dead.damage":true,"dead.spells":true], alert:false)
        #expect(result.contains(.insights))
        #expect(result.contains(.shopping))
    }
}

extension Preview13Tests {
    @Test func aStaleLaneSurfaceIsRetriedOnceThenRearmedOnRecovery() {
        var guardrail = HUDHealth()
        let check1 = !guardrail.repair(mismatch:true, time:1)
        #expect(check1)
        let check2 = guardrail.repair(mismatch:true, time:2)
        #expect(check2)
        let check3 = !guardrail.repair(mismatch:true, time:3)
        #expect(check3)
        let check4 = !guardrail.repair(mismatch:false, time:4)
        #expect(check4)
        let check5 = !guardrail.repair(mismatch:true, time:5)
        #expect(check5)
        let check6 = guardrail.repair(mismatch:true, time:6)
        #expect(check6)
    }
}
extension Preview13Tests {
    @Test func rejectUnrelatedHistoryAndReadNewNames() {
        let board = scoutRoster(#"{"gameData":{"teamOne":[{"championId":11,"displayName":"Visible#EUW"}]}}"#)
        #expect(board?.teams.first?.players.first?.riotId == "Visible#EUW")
        let data = Data(#"{"games":{"games":[{"gameId":2,"gameCreation":1700000000000,"gameDuration":1800,"queueId":420,"participants":[{"participantId":2,"championId":50,"stats":{"win":true}},{"participantId":3,"championId":51,"stats":{"win":false}}]}]}}"#.utf8)
        #expect(LCUClient.scoutSamples(data,puuid:"wrong").isEmpty)
    }

    @MainActor @Test func hudReportExpires() {
        let log = OverlayDiagnostics()
        let date = Date()
        log.trace("old",now:date)
        log.trace("new",now:date.addingTimeInterval(30))
        #expect(!log.minute(now:date.addingTimeInterval(61)).contains("old"))
        #expect(log.minute(now:date.addingTimeInterval(61)).contains("new"))
    }
}

extension Preview13Tests {
    @Test func recentResultsExcludeRemakesAndKeepShortRuns() throws {
        var games = (1...22).map { scoutGame($0,champ: $0 <= 3 ? 1 : 2,win:$0 <= 2) }
        games[20].remake = true
        let stats = try #require(ScoutRecent([games[0]] + games,champion:1))
        #expect(stats.streak == .streak(won:true,count:2))
        #expect(stats.championGames == 3 && stats.championWins == 2)
        #expect(stats.results.count == 20)
        #expect(stats.summary(limit:10) == "10 · 20%")
        #expect(stats.summary(limit:20) == "20 · 10%")
    }
}
