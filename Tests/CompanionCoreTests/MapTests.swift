import Foundation
import Testing
@testable import CompanionCore

struct MapTests {
    @Test func macSettingsIgnoreChatAndUnboundKeys() {
        let json = #"{"files":[{"sections":[{"settings":[{"name":"evtPlayerPingAreaIsWarded","value":"[h]"},{"name":"evtOpenShop","value":"[o]"},{"name":"evtPlayerPingMIA","value":"[<Unbound>]"},{"name":"MinimapScale","value":"1.0000"}]}]}]}"#
        let settings = LeaguePreferences(config:"FlipMiniMap=0\nWidth=3840\nHeight=2160\nGlobalScale=1.0000",
            input:"evtOpenShop=[p]\nevtHoldShowScoreBoard=[Tab]\nevtShowScoreBoard=[o]\nevtChat=secret", persisted:Data(json.utf8))
        #expect(settings.mapLeft == false && settings.hud == 1)
        #expect(settings.keys["Shop"] == "P" && settings.keys["Scoreboard"] == "TAB")
        #expect(settings.keys["Toggle"] == "O" && settings.keys["Ward"] == "H")
        #expect(settings.keys["Missing"] == nil && settings.keys.count == 4)
    }
    @Test func savedCornersOnTranslatedRetinaScreen() throws {
        let frame = CGRect(x:-1920,y:420,width:1920,height:1080)
        let rect = try #require(MapGeometry.corners(CGPoint(x:-300,y:720),CGPoint(x:0,y:420),in:frame))
        let position = try #require(MapGeometry.point(CGPoint(x:-240,y:630),in:rect))
        #expect(abs(position.x-0.2) < 0.001 && abs(position.y-0.3) < 0.001)
        #expect(MapGeometry.point(.zero,in:rect) == nil)
        #expect(MapGeometry.corners(.zero,.zero,in:frame) == nil)
        #expect(MapGeometry.corners(CGPoint(x:-500,y:800),CGPoint(x:-100,y:780),in:frame) == nil)
        #expect(MapGeometry.estimate(frame, left:true,scale:1).minX == frame.minX)
        #expect(MapGeometry.estimate(frame, left:false,scale:1).maxX == frame.maxX)
    }
    @Test func marksAreTemporaryAndJungleLocationsReplace() {
        var book = MapBook()
        book.place(.jungle,point:.init(x:0.2,y:0.5),now:5)
        book.place(.ward,point:.init(x:0.4,y:0.6),now:6)
        book.place(.jungle,point:.init(x:0.7,y:0.2),now:7)
        #expect(book.notes.count == 2)
        book.remove(near:.init(x:0.41,y:0.59))
        #expect(book.notes.last?.kind == .jungle && book.notes.count == 1)
        book.expire(now:99,dead:false)
        #expect(book.notes.isEmpty)
    }
}

extension MapTests {
    @Test func userProfilesPersistAndReset() throws {
        var settings = Settings()
        settings.mapProfiles["external"] = CGRect(x:2,y:3,width:300,height:300)
        settings.watchMinimapKeys = true
        var restored = try JSONDecoder().decode(Settings.self,from:JSONEncoder().encode(settings))
        #expect(restored.mapProfiles["external"] == settings.mapProfiles["external"])
        #expect(restored.watchMinimapKeys)
        restored.restoreGameHUD()
        #expect(restored.mapProfiles["external"] != nil && restored.watchMinimapKeys)
        restored.resetOverlay()
        #expect(restored.mapProfiles.isEmpty && !restored.watchMinimapKeys)
    }
    @Test func alternateBudgetIsSeparateAndSupportsWardReserve() {
        let items = [800,1450,600].map { ItemRef(id:$0,name:"Part",cost:$0) }
        let budget = ShopBudget(items,gold:2050,ward:ItemRef(id:1,name:"ward",cost:75))
        #expect(budget.purchase.map(\.cost) == [1450,600])
        #expect(budget.alternative.map(\.cost) == [1450,75])
        #expect(budget.gap == 800)
        #expect(ShopBudget(items,gold:300).gap == 300)
        #expect(ShopBudget(items,gold:300).alternative.isEmpty)
    }
    @Test func loadingUsesOverviewAndDetailsStayManual() {
        #expect(CompanionDisplay.page(phase:.client(.inProgress),connected:false,automatic:true,details:true,tabHeld:false) == .overview)
        #expect(CompanionDisplay.page(phase:.inGame,connected:true,automatic:false,details:true,tabHeld:false) == .details)
    }
    @Test func missingHistoricalKpDoesNotBecomeZero() throws {
        let sample = try JSONDecoder().decode(PaceSample.self,from:Data(#"{"cs":56}"#.utf8))
        #expect(sample.kp == nil && sample.deaths == nil)
        #expect(Checkpoints.cell(50, [40,nil,50,45,55,60]) == "50 (±0)")
        #expect(Checkpoints.cell(nil, [0,0,0,0,0]) == "—")
        #expect(Checkpoints.cell(12,[nil,nil,0]) == "12")
    }
}

extension MapTests {
    @Test func visionClearedNeverRemovesAJunglerOrMissingMark() {
        var book = MapBook()
        let p = CGPoint(x:0.23,y:0.34)
        book.place(.jungle,point:p,now:100)
        book.place(.ward,point:p,now:101)
        book.place(.clear,point:p,now:102)
        #expect(book.notes.map(\.kind) == [.jungle])
    }
    @Test func unsupportedRadialIsNotADirectDangerPing() {
        let config = LeaguePreferences(input:"evtPlayerPingRadialDanger=[v]\nevtOpenShop=[Ctrl][P]\nevtPlayerPingMIA=[<Unbound>]")
        #expect(config.keys.isEmpty)
    }
    @Test func shopDeathAndTabKeepIndependentLifetimes() {
        var shop = ShopShortcut()
        shop.updateDeath(false)
        shop.show(now:15)
        func moment(_ shop:ShopShortcut, dead:Bool = false, tab:Bool = false) -> OverlayMoment {
            .resolve(tab:tab,dead:dead,time:400,starting:false,shop:shop.open)
        }
        #expect(moment(shop) == .shop)
        #expect(moment(shop,tab:true) == .tab)
        #expect(moment(shop) == .shop)
        shop.updateDeath(true)
        #expect(moment(shop,dead:true) == .dead)
        shop.updateDeath(false)
        #expect(moment(shop) == .alive)
        shop.press(.shop,modified:false,timestamp:50)
        #expect(moment(shop) == .shop)
        shop.press(.escape,modified:false,timestamp:57)
        #expect(moment(shop) == .alive)
    }
    @Test func oneMatchWithAConflictingExplicitIdentityIsNotAValidSample() {
        let data = Data(#"{"games":{"games":[{"gameId":2,"gameCreation":1700000000000,"gameDuration":1800,"queueId":420,"participants":[{"participantId":2,"puuid":"someoneElse","championId":50,"stats":{"win":true}}]}]}}"#.utf8)
        #expect(LCUClient.scoutSamples(data,puuid:"requested").isEmpty)
    }
}

@Test func calibrationNeverCrossesMapOrScreen() throws {
    var s = Settings()
    s.mapProfiles["Dell_1920_1080_SR_A"] = CGRect(x:0,y:0,width:180,height:180)
    #expect(s.nearbyProfile("Dell_1919_1080_SR_A") == "Dell_1920_1080_SR_A")
    for key in ["Dell_1820_1080_SR_A","Mac_1920_1080_SR_A","Dell_1920_1080_ARAM_A","Dell_1920_1080_SR_B"] {
        #expect(s.nearbyProfile(key) == key)
    }
}
