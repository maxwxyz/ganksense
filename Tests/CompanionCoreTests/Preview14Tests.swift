import Testing
import Foundation
@testable import CompanionCore

@Test func extraCardsKeepAnIndependentColumn() {
    let area = CGRect(x:-1920,y:0,width:1920,height:1080)
    let cards:[OverlayModule] = [.timers,.shopping,.jungler,.goal,.spells,.vision,.nextBuy,.pace,.gold]
    let rails = OverlayRails(cards:cards,placements:[:],anchor:.rightUpper,visible:area,
        requestedScale:1,width:260,padding:12,scoreboard:false,timer:false,readable:true)
    #expect(Set(rails.main.cards + rails.opposite.cards).union(rails.overflow.keys) == Set(cards))
    #expect(!rails.overflow.isEmpty)
    #expect(rails.unplaced.isEmpty)
}

@Test func bothSidesAndBuffClocksStayIndependent() {
    var map = RiftNotes()
    map.mark("Blue", at:CGPoint(x:0.22,y:0.5), time:100, duration:300)
    map.mark("Blue", at:CGPoint(x:0.78,y:0.5), time:115, duration:300)
    #expect(map.active(at:135).count == 2)
    #expect(map.active(at:400).count == 1)
    #expect(map.active(at:415).isEmpty)
    #expect(map.active(at:90).isEmpty)
    map.erase(near:CGPoint(x:0.22,y:0.5))
    #expect(map.active(at:140).count == 1)
}

@Test func moduleProfilesAreIndependent() throws {
    var settings = Settings()
    settings.desk.set("support", "defense", "shop", second:false, enabled:true)
    settings.desk.set("support", "defense", "dead", second:true, enabled:true)
    let s = try JSONDecoder().decode(Settings.self,from:JSONEncoder().encode(settings))
    #expect(s.desk.visible("support","defense","shop",second:false))
    #expect(!s.desk.visible("support","defense","shop",second:true))
    #expect(!s.desk.visible("adc","defense","shop",second:false))
    #expect(s.desk.visible("support","defense","dead",second:true))
}

@Test func livePurchasesNeedContinuousObservations() {
    var tracker = PurchaseChanges()
    tracker.observe(["A":[1,2]],at:5)
    tracker.observe(["A":[2,1]],at:6)
    #expect(tracker.fresh.isEmpty)
    tracker.observe(["A":[2,1,1]],at:7)
    #expect(tracker.fresh["A"] == [1])
    tracker.observe(["A":[3]],at:8)
    #expect(tracker.fresh.isEmpty)
    tracker.observe(["A":[3,4]],at:21)
    #expect(tracker.fresh.isEmpty)
    tracker.observe([:],at:22)
    tracker.observe(["A":[3,4,5]],at:23)
    #expect(tracker.fresh.isEmpty)
}
@Test func durabilityAndReserveScenariosUseSeparateAssumptions() {
    #expect(GuideMath.health(1000,100) == 2000)
    #expect(GuideMath.health(1000,0) == 1000)
    #expect(GuideMath.health(1000,-100) == 667)
    #expect(GuideMath.health(1000,.nan) == nil)
    var board = TFTTable()
    board.gold = 49
    #expect(board.project(spending:10,income:5,rounds:2) == [47,56])
    #expect(board.project(spending:50,income:5,rounds:2).isEmpty)
    #expect(board.probability(copies:2,rate:100,budget:2,pool:10,available:1) == 0)
}


@Test func resetHUDRestoresVisibilityAndPreservesPrivacySwitch() {
    var s = Settings()
    s.desk.remember = false
    s.desk.focus = ["league"]
    s.desk.set("mid","fight","tab",second:false,enabled:true)
    s.restoreGameHUD()
    #expect(s.desk.focus.isEmpty)
    s.resetOverlay()
    #expect(s.desk.routes.isEmpty)
    #expect(!s.desk.remember)
}
@Test func oneCampDoesNotRenewTheOtherSideOrLoseItsPickupOnClear() {
    var n = RiftNotes()
    let left = CGPoint(x:0.23,y:0.56)
    let right = CGPoint(x:0.72,y:0.31)
    n.mark("Blue",at:left,time:15,duration:300)
    n.mark("Blue",at:right,time:18,duration:300)
    #expect(n.pickup(for:n.clocks[0],at:74,window:60) == 1)
    #expect(n.pickup(for:n.clocks[1],at:74,window:60) == 4)
    n.collect("Blue")
    #expect(n.pickup(for:n.clocks[1],at:75,window:60) == 0)
    #expect(n.active(at:80).count == 2)
}

