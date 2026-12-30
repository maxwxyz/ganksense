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
