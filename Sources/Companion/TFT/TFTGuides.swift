import CompanionCore
import Foundation

extension TFTReference {
    private func proposalLines() -> [String] {
        guard let catalog, !table.cells.isEmpty else { return [] }
        if let (draft,deck,set,lines) = guideCache, draft == table, deck == book.selected, set == catalog {
            return lines
        }
        let next = table.proposal(catalog,deck:book.selected)
        let lines:[String] = next.field.compactMap { i in
            guard let p = next.cells[i], let u = catalog.units.first(where:{$0.id == p.unit}) else { return nil }
            let moved = table.cells[i]?.id == p.id ? "" : "↗ "
            return moved + u.name + " → \(i/7+1),\(i%7+1) " + p.items.joined(separator:" · ")
        }
        guideCache = (table,book.selected,catalog,lines)
        return lines
    }
    func guides(de:Bool) -> [GuideCard] {
        let deck = book.selected
        let core = deck?.core ?? []
        let units = deck?.shopping ?? []
        func t(_ en:String,_ german:String) -> String { de ? german : en }
        var result = [GuideCard]()
        func add(_ id:String,_ en:String,_ german:String,_ lines:[String]) {
            result.append(GuideCard(id,t(en,german),lines))
        }
        let count = table.phase == 0 ? 4 : table.phase == 1 ? 6 : units.count
        let phase = Array(units.prefix(count))
        add("field","Example board","Beispielboard",phase.map { ($0.core ? "◆ " : "")+$0.title })
        let items = core.map { $0.name + " · " + $0.items.joined(separator:", ") }
        add("gear","Items","Items",items)
        add("plan","Example tempo","Beispieltempo",[deck?.plan ?? "", "L\(table.level) · \(table.gold)g · Reserve \(table.reserve)g"])
        add("parts","Carousel","Karussell",(deck?.carousel ?? []) + core.flatMap { $0.recipes })
        add("flex","Alternative comps","Andere Comps",deck?.alternatives(in:book.decks) ?? [])
        let c = catalog
        let options = c?.units.filter { u in !units.contains(where:{$0.unit.id == u.id}) } ?? []
        let substitutions = units.compactMap { m -> String? in
            let similar = options.filter { $0.front == m.unit.front && !Set($0.traits).isDisjoint(with:m.unit.traits) }
            let names = similar.sorted { ($0.cost,$0.id) < ($1.cost,$1.id) }.prefix(2).map(\.name)
            return names.isEmpty ? nil : (m.core ? "◆ " : "") + m.name + " ↔ " + names.joined(separator:", ")
        }
        add("swap","Similar traits & line","Ähnliche Traits und Reihe",substitutions)
        var holders = [String]()
        for carry in core {
            let interim = units.filter { $0.unit.cost < carry.unit.cost && $0.unit.role != nil && $0.unit.role == carry.unit.role }
            if let first = interim.first, !carry.items.isEmpty {
                holders.append(first.name + " → " + carry.name + " · " + carry.items.joined(separator:", "))
            }
        }
        add("holder","Temporary holders","Zwischenträger",holders)
        add("copies","Copies","Kopien",units.map { member in
            let need = member.stars == 3 ? 9 : member.stars == 2 ? 3 : 1
            return member.title+" · \(table.copies(member.unit.id))/\(need)"
        })
        let counts = c.map{table.traits($0)} ?? [:]
        add("trait","Traits","Traits",counts.keys.sorted().compactMap { c?.progress($0,counts[$0] ?? 0) })
        add("balance","Gold","Gold",[
            "XP \(table.xp) · L\(table.level+1) −\(table.levelCost)g",
            "\(table.budget/2) rolls · "+t("Interest","Zinsen")+" +\(table.interest(spending:table.budget/2*2))g",
            t("Save","Sparen")+" +\(table.interest(spending:0))g"])
        let board = table.field.compactMap { i -> String? in
            guard let p = table.cells[i], let u = c?.units.first(where: { $0.id == p.unit }) else { return nil }
            return "\(i/7+1),\(i%7+1) · "+u.name+" "+String(repeating:"★",count:p.stars)
        }
        add("mine","My layout","Mein Entwurf",board)
        let effects = (c?.augments ?? []).filter { a in
            guard let text = a.detail else { return false }
            return (deck?.traits ?? []).contains { $0.count > 3 && text.localizedCaseInsensitiveContains($0) }
        }
        add("aug","Augment text matches","Augment-Treffer",effects.map { $0.name + " · " + ($0.detail ?? "") })
        let pivot = book.decks.first { $0.id == table.compare }
        add("pivot","Pivot","Wechsel",deck.flatMap { d in pivot.map { table.pivot(d,other:$0) } } ?? [])
        let roll = c?.units.first(where: { $0.id == table.target })
        var odds = [String]()
        if let roll, let rate = table.odds[table.level*100+roll.cost],
           let p = table.optimizedOdds(rate:rate,budget:table.budget,pool:table.pool,available:table.remaining) {
            odds.append("≥1 "+roll.name+" · ≈"+p.formatted(.percent.precision(.fractionLength(1))))
            odds.append("L\(table.level) · \(rate)% · \(table.remaining)/\(table.pool) · \(table.budget/2) rolls")
        }
        add("odds","Roll estimate","Roll-Schätzung",odds)
        let recipes = (c?.items ?? []).filter { it in
            let parts = it.components
            return parts.count == 2 && parts.allSatisfy { p in
                table.components.filter { $0 == p }.count >= parts.filter { $0 == p }.count
            }
        }
        add("recipes","Possible recipes","Mögliche Rezepte",recipes.map { $0.name + " · " + $0.ingredients.joined(separator:"+") })
        add("boardPlan","Board comparison","Board-Vergleich",proposalLines())
        add("shape","Position examples","Positionen",[
            t("Area damage · spread the back line","Flächenschaden · hintere Reihe verteilen"),
            t("Divers · keep a guard by the carry","Taucher · Schutz neben dem Carry"),
            t("Heavy front · focus one side","Starke Front · eine Seite fokussieren")])
        return result
    }
}
