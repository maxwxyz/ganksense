import Foundation

/// A second basket is a mutually exclusive alternative, never added to the first.
package struct ShopBudget {
    package let purchase: [ItemRef]
    package let alternative: [ItemRef]
    package let gap: Int?
    package init(_ parts:[ItemRef], gold:Int, ward:ItemRef? = nil) {
        let wallet = max(gold,0)
        let best = ShoppingPlan.affordable(parts,gold:wallet)
        purchase = best
        let left = wallet - best.reduce(0) { $0 + $1.cost }
        var rest = parts
        for item in best {
            if let i = rest.firstIndex(of:item) { rest.remove(at:i) }
        }
        gap = rest.map(\.cost).filter { $0 > left }.min().map { $0 - left }
        if !parts.isEmpty, let ward, ward.cost > 0, ward.cost <= wallet {
            alternative = ShoppingPlan.affordable(parts,gold:wallet-ward.cost) + [ward]
        } else {
            var other = [ItemRef]()
            for i in parts.indices where best.contains(parts[i]) {
                var available = parts
                available.remove(at:i)
                let candidate = ShoppingPlan.affordable(available,gold:wallet)
                if candidate != best, candidate.contains(where: { rest.contains($0) }),
                   candidate.reduce(0, { $0 + $1.cost }) > other.reduce(0, { $0 + $1.cost }) {
                    other = candidate
                }
            }
            alternative = other
        }
    }
}

extension Coordinator {
    package func shoppingOptions(_ parts:[ItemRef], gold:Int) -> [String] {
        let player = snapshot?.me
        var reserve: ItemRef?
        // Summoner's Rift, current Data Dragon patch, Control Ward ID 2055.
        if player?.position.flatMap(Role.init(livePosition:)) == .support,
           snapshot?.isSummonersRift == true, let player, player.hasInventory,
           !player.items.contains(where:{ $0.itemID == 2055 }),
           player.items.filter({ (0..<6).contains($0.slot) }).count < 6,
           let ward = itemCatalog?.item(2055), ward.onSummonersRift, ward.inStore, ward.purchasable {
            reserve = ItemRef(ward)
        }
        let basket = ShopBudget(parts,gold:gold,ward:reserve)
        var lines = [String]()
        let occupied = player?.items.filter { (0..<6).contains($0.slot) }.count ?? 6
        if !basket.alternative.isEmpty, reserve == nil || basket.alternative.count + occupied <= 6 {
            let names = basket.alternative.map { displayItem($0) }.joined(separator:" + ")
            let price = basket.alternative.reduce(0) { $0 + $1.cost }
            lines.append((uiLanguage == "de" ? "Oder " : "Or ") + names + " · \(price)g")
        }
        if let gap = basket.gap {
            lines.append((uiLanguage == "de" ? "Nächste Komponente" : "Next part") + " · −\(gap)g")
        }
        return lines
    }
}
