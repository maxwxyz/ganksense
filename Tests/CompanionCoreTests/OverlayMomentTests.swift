import Testing
@testable import CompanionCore

@Test func overlayMomentPriority() {
    #expect(OverlayMoment.resolve(tab: true, dead: true, time: 12, starting: true) == .tab)
    #expect(OverlayMoment.resolve(tab: false, dead: true, time: 12, starting: true) == .dead)
    #expect(OverlayMoment.resolve(tab: false, dead: false, time: 89, starting: true) == .start)
    #expect(OverlayMoment.resolve(tab: false, dead: false, time: 90, starting: true) == .alive)
    #expect(OverlayMoment.alive.modules(.everything).isEmpty)
    #expect(OverlayMoment.dead.modules(.standard).contains(.gold))
    #expect(!OverlayMoment.dead.modules(.minimal).contains(.gold))
    #expect(OverlayMoment.tab.modules(.standard).contains(.gold))
    let order = OverlayModule.ordered([.gold, .gold])
    #expect(order.first == .gold)
    #expect(order.count == OverlayModule.allCases.count)
}

@Test func missingPartsConsumeEachOwnedCopyOnlyOnce() {
    let catalog = ItemCatalog(version: "test", items: [
        1: DDItem(id: 1, name: "Part", goldTotal: 100),
        2: DDItem(id: 2, name: "Upgrade", from: [1], goldTotal: 250),
        3: DDItem(id: 3, name: "Final", from: [2, 2], goldTotal: 600)
    ])
    #expect(ShoppingPlan.components(target: 3, catalog: catalog, inventory: [1]).map(\.cost) == [150, 250])
    #expect(ShoppingPlan.components(target: 3, catalog: catalog, inventory: [2, 1]).map(\.cost) == [150])
    #expect(ShoppingPlan.components(target: 3, catalog: catalog, inventory: [2, 2]).isEmpty)
}

@Test func deathIsVisibleWithoutBuildCatalogGoldOrScores() throws {
    let s = try decodeSnapshot(json: """
        {"gameData":{"mapName":"Map11","gameMode":"classic","gameTime":216},
         "activePlayer":{"riotId":"local#1"},
         "allPlayers":[{"riotId":"local#1","respawnTimer":4.1,"team":"ORDER"}]}
        """)
    let info = try #require(MatchInsights(s))
    #expect(info.dead && info.respawnSeconds == 5)
    #expect(info.gold == nil && info.pace.isEmpty && info.lastDeath == nil)
    let moment = OverlayMoment.resolve(tab: false, dead: info.dead, time: 216, starting: false)
    for preset in OverlayPreset.allCases {
        #expect(moment.modules(preset).contains(.insights))
        #expect(OverlayMoment.tab.modules(preset).contains(.insights))
    }
    #expect(!OverlayMoment.alive.modules(.everything).contains(.insights))
}

@Test func liveInsightsFollowRespawnAndNeverRenderSummonerNames() throws {
    var s = try decodeSnapshot(json: """
        {"gameData":{"mapNumber":"11","gameMode":"CLASSIC","gameTime":600},
         "activePlayer":{"riotId":"local#1","currentGold":918.9},
         "allPlayers":[{"riotId":"local#1","isDead":true,"respawnTimer":0,"team":"ORDER",
           "scores":{"kills":1,"assists":2,"creepScore":80}},
          {"riotId":"ally#1","team":"ORDER","scores":{"kills":5,"assists":1}},
          {"riotId":"other#1","team":"CHAOS","championName":"Zed"}],
         "events":{"Events":[{"EventName":"ChampionKill","EventTime":599,"VictimName":"local#1","KillerName":"other#1"}]}}
        """)
    let info = try #require(MatchInsights(s))
    #expect(info.dead && info.respawnSeconds == nil && info.gold == 918)
    #expect(info.pace.contains("8.0 CS/min") && info.pace.contains("50%"))
    #expect(info.lastDeath == "Last death · Zed")
    #expect(info.alive == "Alive   Us 1  ·  Them 1")
    s.allPlayers[0].isDead = false
    #expect(MatchInsights(s)?.lastDeath == nil)
    s.activePlayer = nil
    #expect(MatchInsights(s) == nil)
}

@Test func gameplayFocusMatchesWindowAliasesAndExcludesLauncher() {
    #expect(LeagueProcess.identify(bundleID: "com.riotgames.leagueoflegends.gameclient", executable: nil) == .game)
    #expect(LeagueProcess.identify(bundleID: nil, executable: "League of Legends") == .game)
    #expect(LeagueProcess.identify(bundleID: nil, executable: "LeagueofLegends") == .game)
    #expect(LeagueProcess.identify(bundleID: "com.riotgames.LeagueofLegends.LeagueClientUx",
                                   executable: "League of Legends") == .client)
    #expect(LeagueProcess.identify(bundleID: nil, executable: "LeagueClientUx") == .client)
    #expect(LeagueProcess.identify(bundleID: "com.example.browser", executable: "Browser") == nil)
}
