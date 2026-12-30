import Foundation

/// Local scratchpad. No client, opponent or account data, no network requests.
/// Board, bench, stars, items and normal shop rules follow the standard Set 19
/// planner (TFTFormation, TFTPlan, https://teamfighttactics.leagueoflegends.com/en-us/how-to-play/).
/// Special modes and modifiers can change these assumptions.
package struct TFTTable: Equatable, Sendable {
    package struct Piece: Equatable, Identifiable, Sendable {
        package var id = UUID()
        package var unit: String
        package var stars = 1
        package var items: [String] = []
    }
    package var cells = [Int:Piece]()
    package var bag = [String]()
    package var components = [TFTComponent]()
    package var level = 1
    package var slots = 0
    package var gold = 0
    package var reserve = 0
    package var xp = 0
    package var target = ""
    package var compare = ""
    package var emblem = ""
    package var phase = 2
    package var mirror = false
    package var odds = [Int:Int]()
    package var pool = 0
    package var remaining = 0
    package var spread = false
    package var guardCarry = false
    package var stack = false
    package init() {}
    package var count:Int { min(28,max(1,slots > 0 ? slots : level)) }
    package var field:[Int] { cells.keys.filter { $0 < 28 }.sorted() }
    package mutating func add(_ id:String) {
        guard let slot = (Array(28..<37) + Array(0..<28)).first(where:{ cells[$0] == nil }) else { return }
        cells[slot] = Piece(unit:id)
    }
    package mutating func swap(_ a:Int,_ b:Int) {
        guard a != b,(0..<37).contains(a),(0..<37).contains(b) else { return }
        let piece = cells[a]
        cells[a] = cells[b]
        cells[b] = piece
    }
    package func copies(_ unit:String) -> Int {
        cells.values.filter { $0.unit == unit }.reduce(0) { $0 + [1,3,9][min(2,max(0,$1.stars-1))] }
    }

    package func traits(_ c:TFTCatalog) -> [String:Int] {
        let ids = Set(field.compactMap { cells[$0]?.unit })
        var counts = [String:Int]()
        for unit in c.units where ids.contains(unit.id) {
            for trait in Set(unit.traits) { counts[trait,default:0] += 1 }
        }
        if !emblem.isEmpty { counts[emblem,default:0] += 1 }
        return counts
    }

    /// Greedy swaps followed by a local search. Scores are planning preferences,
    /// not actual unit power, placement predictions or combat probabilities.
    package func proposal(_ c:TFTCatalog, deck:TFTDeck?) -> Self {
        var next = self
        let data = Dictionary(c.units.map{ ($0.id,$0) },uniquingKeysWith:{ a,_ in a })
        let core = Set(deck?.core.map(\.unit.id) ?? [])
        let goal = Set(deck?.units.map(\.unit.id) ?? [])
        let levels = c.traitLevels
        let keys = cells.keys.sorted()
        let capacity = min(cells.count,count)
        guard capacity > 0, cells.count-capacity <= 9 else { return self }
        func score(_ ids:[Int]) -> Int {
            var value = 0, frontline = false
            var counts = [String:Int](), seen = Set<String>()
            for index in ids {
                guard let p = cells[index], let unit = data[p.unit] else { continue }
                value += p.stars*9 + unit.cost + p.items.count*2
                if !seen.insert(p.unit).inserted { continue }
                if unit.front { frontline = true }
                value += core.contains(p.unit) ? 13 : goal.contains(p.unit) ? 7 : 2
                for t in Set(unit.traits) { counts[t,default:0] += 1 }
            }
            if !emblem.isEmpty { counts[emblem,default:0] += 1 }
            for (name,n) in counts { value += (levels[name]?.filter { $0 <= n }.count ?? 0)*7 }
            return value + (frontline ? 10 : 0)
        }
        var chosen = [Int]()
        while chosen.count < capacity {
            let options = keys.filter { !chosen.contains($0) }
            guard let best = options.max(by:{ score(chosen+[$0]) < score(chosen+[$1]) }) else { break }
            chosen.append(best)
        }
        for i in chosen.indices {
            let base = score(chosen)
            var better = base
            var swap = chosen
            for other in keys where !chosen.contains(other) {
                var test = chosen
                test[i] = other
                let s = score(test)
                if s > better { better = s; swap = test }
            }
            chosen = swap
        }
        next.cells = [:]
        for index in chosen {
            guard let p = cells[index] else { continue }
            let unit = data[p.unit]
            let front = spread ? [0,6,3,1,5,2,4] : guardCarry ? [3,26,4,2,5,0,6] :
                        stack ? [5,6,4,3,2,1,0] : [3,2,4,1,5,0,6]
            let back = spread ? [21,27,24,22,26,23,25] : guardCarry ? [27,25,24,23,22,21] :
                       stack ? [27,26,25,24,23,22,21] : [27,26,21,22,25,23,24]
            let preferred = unit?.front == true ? front : (unit?.range ?? 2) > 1 ? back : [10,11,9,12,8]
            let options = preferred + Array(0..<28)
            if let cell = options.map({ mirror ? $0/7*7+6-$0%7 : $0 }).first(where:{ next.cells[$0] == nil }) {
                next.cells[cell] = p
            }
        }
        for (i,key) in keys.filter({ !chosen.contains($0) }).enumerated() { next.cells[28+i] = cells[key] }
        // Equipped items stay attached. Allocate each loose item once, to a documented
        // comp holder first or an example for the unit's own role.
        var priorities = [Int:[String]]()
        for i in next.field {
            guard let p = next.cells[i], let u = data[p.unit] else { continue }
            let exact = deck?.units.first(where:{ $0.unit.id == u.id })?.items ?? []
            priorities[i] = exact + TFTPreferences.items(u,catalog:c,role:nil).map(\.name)
        }
        next.bag = []
        for item in bag {
            let candidates = next.field.filter { i in
                guard let p = next.cells[i] else { return false }
                return p.items.count < 3 && !p.items.contains(item) && priorities[i]?.contains(item) == true
            }
            if let i = candidates.min(by:{ (priorities[$0]?.firstIndex(of:item) ?? 999) < (priorities[$1]?.firstIndex(of:item) ?? 999) }) {
                next.cells[i]?.items.append(item)
            } else { next.bag.append(item) }
        }
        return next
    }

    package func pivot(_ deck:TFTDeck,other:TFTDeck) -> [String] {
        let previous = Set(deck.units.map(\.unit.id))
        let common = other.units.filter { previous.contains($0.unit.id) }
        let extra = other.units.filter { !previous.contains($0.unit.id) }
        var stock = deck.units.flatMap(\.items)
        let items = other.units.flatMap(\.items).filter { name in
            guard let index = stock.firstIndex(of:name) else { return false }
            stock.remove(at:index)
            return true
        }
        let names = Set(deck.units.flatMap(\.unit.traits)).intersection(other.units.flatMap(\.unit.traits))
        return ["= \(common.count)/\(other.units.count) · " + common.map(\.name).joined(separator:", "),
                "+ " + extra.map(\.name).joined(separator:", "), "◆ \(items.count) · " + items.joined(separator:", "),
                "∩ " + names.sorted().joined(separator:", ")]
    }

    /// Chance of at least one hit, independent slots, constant pool and no buys.
    /// Rate and pool are explicit inputs. Never assume a live opponent inventory.
    package func optimizedOdds(rate:Int,budget:Int,pool:Int,available:Int) -> Double? {
        guard (0...100).contains(rate), (0...10000).contains(budget),
              pool > 0, (0...pool).contains(available) else { return nil }
        let slot = Double(rate)/100 * (Double(available)/Double(pool))
        return 1-pow(1-slot, Double((budget/2)*5))
    }
    package var levelCost:Int { ((max(0,min(1000,xp))+3)/4)*4 }
    package var budget:Int { max(0,gold-reserve) }
    package func interest(spending:Int) -> Int { min(5,max(0,gold-spending)/10) }
}

extension TFTCatalog.Unit {
    package var front:Bool {
        let label = role?.lowercased() ?? ""
        return ["tank","fighter","bruiser","front"].contains { label.contains($0) }
    }
}

extension TFTTable {
    /// Set 19 standard examples only. Interest on the balance before each income,
    /// ignoring streaks, rewards and changes to caps. Income is a manual input.
    package func project(spending:Int,income:Int,rounds:Int) -> [Int] {
        guard (0...999).contains(gold),(0...gold).contains(spending),
              (0...999).contains(income),(1...20).contains(rounds) else { return [] }
        var balance = gold-spending
        return (0..<rounds).map { _ in
            balance += income + min(5,balance/10)
            return balance
        }
    }

    /// Binomial approximation. Do not present an exact pool simulation.
    package func probability(copies:Int,rate:Int,budget:Int,pool:Int,available:Int) -> Double? {
        guard (1...9).contains(copies),
              optimizedOdds(rate:rate,budget:budget,pool:pool,available:available) != nil else { return nil }
        guard available >= copies else { return 0 }
        let p = Double(rate)/100 * Double(available)/Double(pool)
        var v = Array(repeating:0.0,count:copies)
        v[0] = 1
        for _ in 0..<(budget/2*5) {
            for i in v.indices.reversed() {
                v[i] = v[i]*(1-p) + (i == 0 ? 0 : v[i-1]*p)
            }
        }
        return max(0,min(1,1-v.reduce(0,+)))
    }
}
