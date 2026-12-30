import Foundation
import Testing
@testable import CompanionCore

struct ShopDetectionTests {
    @Test func aShopPressCannotLeaveOnlyLanePins() {
        let order: [OverlayModule] = [.vision, .goal, .nextBuy, .shopping, .jungler]
        for preset in OverlayPreset.allCases {
            for pins: Set<OverlayModule> in [[.vision, .goal], [.goal, .jungler]] {
                let cards = OverlayMoment.shop.cards(preset: preset, ordered: order, pins: pins,
                    available: Set(order), custom: [:], alert: false)
                #expect(cards.count == 2)
                #expect(cards.contains(.shopping))
                #expect(cards.contains(pins.contains(.jungler) ? .jungler : .vision))
                let fallback = OverlayMoment.shop.cards(preset: preset, ordered: order, pins: pins,
                    available: Set(order), custom: ["shop.shopping": false], alert: false)
                #expect(fallback.contains(.nextBuy))
                #expect(!fallback.contains(.shopping))
            }
        }
    }

    @Test func respectExplicitlyDisabledShoppingCards() {
        let pins: Set<OverlayModule> = [.goal, .vision]
        let cards = OverlayMoment.shop.cards(preset: .standard, ordered: [], pins: pins,
            available: Set(OverlayModule.allCases), custom: ["shop.shopping": false, "shop.nextBuy": false], alert: false)
        #expect(Set(cards) == pins)
    }
}

extension ShopDetectionTests {
    @Test func shortPressBetweenSamplesAndOneTogglePerPhysicalPress() {
        var shop = ShopShortcut()
        func poll(_ down: Bool, _ now: Double) {
            shop.sample(p: down, escape: false, enter: false, modified: false, now: now)
        }
        poll(false, 0)
        shop.press(.shop, modified: false, timestamp: 0.003)
        poll(false, 0.016)
        #expect(shop.open)
        // The global key-down notification arrives after the polling timer saw the same press.
        poll(true, 1)
        shop.press(.shop, modified: false, timestamp: 0.995)
        #expect(!shop.open)
        poll(false, 2)
        // And the other way around.
        shop.press(.shop, modified: false, timestamp: 3)
        poll(true, 3.01)
        poll(true, 3.04)
        #expect(shop.open)
        shop.press(.escape, modified: false, timestamp: 4)
        #expect(!shop.open)
    }

    @Test func shortChatAndModifiedTapsDoNotToggleShopping() {
        var shop = ShopShortcut()
        shop.press(.enter, modified: false, timestamp: 1)
        shop.press(.shop, modified: false, timestamp: 2)
        #expect(!shop.open)
        shop.press(.enter, modified: false, timestamp: 3)
        shop.press(.shop, modified: true, timestamp: 4)
        #expect(!shop.open)
        shop.press(.shop, modified: false, timestamp: 5)
        shop.press(.enter, modified: false, timestamp: 6)
        #expect(shop.open)
        shop.press(.shop, modified: false, timestamp: 7)
        #expect(!shop.open)
        shop.show(now: 9)
        shop.press(.shop, modified: false, timestamp: 8)
        #expect(shop.open)
    }
}

extension ShopDetectionTests {
    @Test func goldClickIsOptInAndRelativeToThisGameWindow() throws {
        let area = CGRect(x: -1920, y: 120, width: 1920, height: 1080)
        let point = CGPoint(x: -680, y: 142)
        #expect(ShopButton(point: .zero, in: area, aram: false) == nil)
        #expect(ShopButton(point: CGPoint(x: -500, y: 700), in: area, aram: false) == nil)
        let target = try #require(ShopButton(point: point, in: area, aram: false))
        #expect(target.matches(point, in: area, aram: false))
        #expect(!target.matches(point, in: area, aram: true))
        #expect(!target.matches(CGPoint(x: -780, y: 142), in: area, aram: false))
        #expect(!target.matches(point, in: area.insetBy(dx: 20, dy: 20), aram: false))
        let moved = CGRect(origin: .zero, size: area.size)
        #expect(target.matches(CGPoint(x: 1245, y: 23), in: moved, aram: false))
        #expect(!target.matches(point, in: moved, aram: false))
        var settings = try JSONDecoder().decode(Settings.self, from: Data("{}".utf8))
        #expect(settings.shopButton == nil)
        settings.shopButton = target
        var restored = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(settings))
        #expect(restored.shopButton == target)
        restored.resetOverlay()
        #expect(restored.shopButton == nil)
    }
}

extension ShopDetectionTests {
    @Test func explicitOffBeatsOlderPinsForEveryCardAndView() {
        for moment in [OverlayMoment.tab, .dead, .shop] {
            for card in OverlayModule.allCases {
                var s = Settings()
                s.select(card, for: .alive, enabled: true)
                s.select(card, for: moment, enabled: false)
                #expect(!s.isSelected(card, for: moment))
                let chosen = moment.cards(preset: s.overlayPreset, ordered: [card], pins: [card],
                                          available: [card], custom: s.cardMoments, alert: false)
                #expect(chosen.isEmpty)
                #expect(!moment.includes(card, preset: s.overlayPreset, pins: [card], custom: s.cardMoments))
            }
        }
    }

    @Test func goldCardReactivatesTheSourceFromAnyColumn() {
        for moment in [OverlayMoment.alive, .shop, .dead, .tab] {
            var s = Settings()
            s.showGoldLead = false
            #expect(!s.isSelected(.gold, for: moment))
            s.select(.gold, for: moment, enabled: true)
            #expect(s.showGoldLead)
            #expect(s.isSelected(.gold, for: moment))
        }
    }
}

extension ShopDetectionTests {
    @Test func laneFollowsEveryCheckboxEvenWithOtherPins() throws {
        for preset in OverlayPreset.allCases {
            for card in OverlayModule.allCases {
                var s = Settings()
                s.overlayPreset = preset
                s.persistentCards = [.vision, .goal, .jungler, .nextBuy]
                s.select(card, for: .alive, enabled: false)
                func visible(_ settings: Settings) -> [OverlayModule] {
                    OverlayMoment.alive.cards(preset: settings.overlayPreset, ordered: [.vision, .goal],
                        pins: settings.persistentCards, available: Set(OverlayModule.allCases),
                        custom: settings.cardMoments, alert: false)
                }
                #expect(!visible(s).contains(card))
                s.select(card, for: .alive, enabled: true)
                let restored = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(s))
                #expect(Set(visible(restored)) == restored.persistentCards)
                #expect(visible(restored).contains(card))
            }
        }
    }

    @Test func laneDoesNotDiscardTheOtherEdgeWhenOneIsFull() {
        let pins: Set<OverlayModule> = [.goal, .vision, .nextBuy, .jungler, .pace]
        let cards = OverlayMoment.alive.cards(preset: .standard, ordered: [.goal, .nextBuy, .jungler],
                        pins: pins, available: pins, custom: [:], alert: false)
        for size in [CGSize(width: 1440, height: 900), CGSize(width: 1920, height: 1080)] {
            let rails = OverlayRails(cards: cards, placements: [:], anchor: .rightUpper,
                visible: CGRect(origin: .zero, size: size), requestedScale: 1, width: 260, padding: 12,
                scoreboard: false, timer: false, heights: [.nextBuy: 103, .vision: 160], readable: true)
            #expect(rails.main.cards == [.goal, .nextBuy, .jungler])
            #expect(rails.opposite.cards == [.vision, .pace])
        }
    }
}

extension ShopDetectionTests {
    @Test func lanePinsAndScoreboardClickNeverReplaceOtherViews() {
        let saved: Set<OverlayModule> = [.goal, .vision, .pace, .nextBuy, .jungler]
        for moment in [OverlayMoment.alive, .start, .shop, .dead, .tab] {
            let pins = moment.pins(lane: saved, temporary: .coaching)
            let cards = moment.cards(preset: .standard, ordered: [], pins: pins,
                available: Set(OverlayModule.allCases), custom: [:], alert: false)
            switch moment {
            case .alive, .start: #expect(Set(cards) == saved.union([.coaching]))
            default: #expect(Set(cards) == moment.modules(.standard))
            }
        }
    }
}

extension ShopDetectionTests {
    @Test func missingInventoryIsNotTheEndOfTheBuild() throws {
        var snapshot = try loadSnapshot("allgamedata_midgame")
        func message(_ ready: Bool = true) -> String {
            ShoppingPlan.unavailableReason(snapshot: snapshot, catalogReady: ready)
        }
        #expect(message(false) == "Loading the item catalog")
        #expect(message() == "No further purchase in this build")
        let me = try #require(snapshot.me)
        let index = try #require(snapshot.allPlayers.firstIndex(of: me))
        snapshot.allPlayers[index].hasInventory = false
        #expect(message() == "Waiting for inventory")
    }

    @Test func shopSearchCannotBeToggledByAHeldQuickShortcut() {
        var shop = ShopShortcut()
        shop.sample(p: false, escape: false, enter: false, modified: false, now: 1)
        shop.show(now: 2)
        // The user released the modifiers of Option-Command-P first.
        shop.sample(p: true, escape: false, enter: false, modified: false, now: 2.01)
        #expect(shop.open)
        shop.sample(p: false, escape: false, enter: false, modified: false, now: 2.04)
        shop.sample(p: true, escape: false, enter: false, modified: false, now: 3)
        #expect(!shop.open)
    }
}
