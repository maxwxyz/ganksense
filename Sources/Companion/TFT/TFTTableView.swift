import SwiftUI
import CompanionCore

/// Both windows edit one draft. Selection is local to each view.
struct TFTTableView: View {
    let model:AppModel
    let catalog:TFTCatalog
    @State private var slot:Int?
    @State private var group = 0
    @State private var search = ""
    @State private var item = ""
    @State private var cost = 1
    @State private var income = 0
    @State private var rounds = 3
    @State private var purchase = 0
    @State private var desired = 1
    @State private var scenario = 0
    @State private var augment = ""
    private var ref:TFTReference { model.tftReference }
    private var book:TFTBook { ref.book }
    private var table:TFTTable { ref.table }
    private var deck:TFTDeck? { book.selected }
    private var de:Bool { model.coordinator.uiLanguage == "de" }
    private func t(_ en:String,_ german:String) -> String { de ? german : en }
    private func change(_ edit:(inout TFTTable)->Void) {
        var next = table
        edit(&next)
        if next != table { ref.undoTable = table; ref.table = next }
    }
    private func bind<V>(_ key:WritableKeyPath<TFTTable,V>) -> Binding<V> {
        Binding(get:{table[keyPath:key]},set:{ value in change { $0[keyPath:key] = value } })
    }
    private func unit(_ id:String) -> TFTCatalog.Unit? { catalog.units.first { $0.id == id } }
    private func number(_ title:String,_ path:WritableKeyPath<TFTTable,Int>,_ range:ClosedRange<Int>) -> some View {
        let n = table[keyPath:path]
        return HStack(spacing:3) {
            Text(title)
            Button("−") { change { $0[keyPath:path] = max(range.lowerBound,n-1) } }
            TextField(title,value:Binding(get:{ n },set:{ value in
                change { $0[keyPath:path] = min(range.upperBound,max(range.lowerBound,value)) }
            }),format:.number).frame(width:42).textFieldStyle(.roundedBorder)
            Button("+") { change { $0[keyPath:path] = min(range.upperBound,n+1) } }
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                number("Level",\.level,1...10)
                number(t("Slots","Plätze"),\.slots,0...12).help("0 = Level")
                Spacer()
                Button("↶") { if let previous = ref.undoTable { ref.table = previous; ref.undoTable = nil; slot = nil } }
                    .disabled(ref.undoTable == nil)
                Button(t("Reset","Leeren")) { change { $0 = TFTTable() }; slot = nil }
            }
            Picker(t("View","Ansicht"),selection:$group) {
                Text("Board").tag(0)
                Text("Items").tag(1)
                Text("Gold").tag(2)
                Text("Pivot").tag(3)
                Text(t("Compare","Vergleich")).tag(4)
            }.labelsHidden().pickerStyle(.segmented)
            if group == 2 { economy }
            else if group == 3 { pivot }
            else {
                if group == 4 { optimization }
                else {
                    grid(table,editing:true)
                    if let slot,let p = table.cells[slot],let u = unit(p.unit) { selected(p,u,slot) }
                    TextField(t("Search","Suche"),text:$search).textFieldStyle(.roundedBorder)
                    if group == 0 { roster } else { equipment }
                }
            }
        }.font(.callout).controlSize(.small).buttonStyle(.bordered)
    }

    private func grid(_ value:TFTTable,editing:Bool) -> some View {
        VStack(alignment:.leading,spacing:4) {
            HStack {
                Text("Board  \(value.field.count)/\(value.count)").bold()
                    .foregroundStyle(value.field.count > value.count ? Color.orange : Color.mint)
                Text(t("Select → swap","Auswählen → tauschen")).font(.caption)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:7),spacing:3) {
                ForEach(0..<28,id:\.self) { i in cell(i,value,editing) }
            }
            Text(t("Bench","Bank")).bold()
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:9),spacing:2) {
                ForEach(28..<37,id:\.self) { i in cell(i,value,editing) }
            }
            let traits = value.traits(catalog)
            Text(traits.keys.sorted().map{ catalog.progress($0,traits[$0] ?? 0) }.joined(separator:" · "))
                .foregroundStyle(.mint)
        }
    }

    private func cell(_ i:Int,_ value:TFTTable,_ editing:Bool) -> some View {
        Button {
            if let source = slot {
                change { $0.swap(source,i) }
                slot = nil
            } else if table.cells[i] != nil { slot = i }
        } label: {
            VStack(spacing:0) {
                if let p = value.cells[i], let u = unit(p.unit) {
                    TFTPortrait(unit:u,size:24)
                    Text(String(repeating:"★",count:p.stars)).foregroundStyle(.yellow).font(.caption2)
                    if !p.items.isEmpty { TFTStrip(names:p.items,size:11) }
                } else { Text("·") }
            }.frame(maxWidth:.infinity,minHeight:41)
                .background(Color.teal.opacity(editing && slot == i ? 0.8 : 0.16),in:RoundedRectangle(cornerRadius:5))
        }.buttonStyle(.plain).allowsHitTesting(editing)
            .help(value.cells[i].flatMap{unit($0.unit)?.name} ?? "—")
    }

    private func selected(_ piece:TFTTable.Piece,_ u:TFTCatalog.Unit,_ i:Int) -> some View {
        VStack(alignment:.leading) {
            HStack {
                Text(u.name).bold()
                Button(String(repeating:"★",count:piece.stars)) { change { $0.cells[i]?.stars = piece.stars % 3 + 1 } }
                let copies = table.copies(u.id)
                Text("×\(copies)" + (copies < 9 ? " · +\((copies < 3 ? 3 : 9)-copies)" : ""))
                Button("+") { change { $0.add(u.id) } }
                Button("×") {
                    change { $0.cells[i] = nil; $0.bag += piece.items }
                    slot = nil
                }
            }
            ForEach(piece.items.indices,id:\.self) { k in
                Button("− " + piece.items[k]) {
                    change { draft in
                        guard draft.cells[i]?.id == piece.id, draft.cells[i]?.items == piece.items,
                              piece.items.indices.contains(k) else { return }
                        draft.cells[i]?.items.remove(at:k)
                        draft.bag.append(piece.items[k])
                    }
                }
            }
            let options = TFTPreferences.items(u,catalog:catalog,role:nil).prefix(3).map(\.name)
            TFTStrip(names:Array(options))
            Text(options.joined(separator:" · ")).font(.caption)
        }
    }
    private var roster:some View {
        LazyVGrid(columns:[GridItem(.adaptive(minimum:110))]) {
            ForEach(catalog.units.filter { matches(([$0.name]+$0.traits).joined(separator:" ")) }) { u in
                Button { change { $0.add(u.id) } } label: {
                    HStack { TFTPortrait(unit:u,size:22); Text(u.name).lineLimit(1); Text("\(u.cost)g").foregroundStyle(.yellow) }
                }
            }
        }
    }
    private func matches(_ s:String) -> Bool { search.isEmpty || s.localizedCaseInsensitiveContains(search) }
    private var equipment:some View {
        VStack(alignment:.leading) {
            Text(t("Select a unit, then an item to equip it.","Einheit auswählen, dann ein Item zuweisen."))
            ForEach(table.bag.indices,id:\.self) { i in
                let name = table.bag[i]
                HStack {
                    TFTStrip(names:[name])
                    Button(name) {
                        guard let slot, let p = table.cells[slot], p.items.count < 3 else { return }
                        change { draft in
                            guard draft.bag.indices.contains(i),draft.bag[i] == name else { return }
                            draft.cells[slot]?.items.append(name)
                            draft.bag.remove(at:i)
                        }
                    }
                    Button("×") { change { if $0.bag.indices.contains(i), $0.bag[i] == name { $0.bag.remove(at:i) } } }
                }
            }
            LazyVGrid(columns:[GridItem(.adaptive(minimum:84))]) {
                ForEach(TFTComponent.allCases,id:\.self) { part in
                    Button { change { if $0.components.count < 20 { $0.components.append(part) } } } label:{
                        VStack { TFTStrip(names:[part.name]); Text(part.rawValue+" ×\(table.components.filter{$0 == part}.count)") }
                    }
                }
            }
            Button(t("Clear components","Komponenten leeren")) { change { $0.components = [] } }
            ForEach(catalog.items.filter { matches($0.name) }) { it in
                let pair = it.components
                let possible = pair.count == 2 && pair.allSatisfy { p in
                    table.components.filter { $0 == p }.count >= pair.filter { $0 == p }.count
                }
                HStack {
                    Button { change { $0.bag.append(it.name) }; item = it.name } label: {
                        TFTStrip(names:[it.name]); Text(it.name+" +")
                    }
                    TFTStrip(names:it.ingredients)
                    if possible {
                        Button(t("Build","Bauen")) {
                            change { draft in
                                for p in pair { if let i = draft.components.firstIndex(of:p) { draft.components.remove(at:i) } }
                                draft.bag.append(it.name)
                            }
                        }
                    }
                }
            }
        }
    }

    private var projection:some View {
        DisclosureGroup(t("Compare balances","Gold vergleichen")) {
            Stepper(t("Income per round","Einkommen je Runde")+" · \(income)g",value:$income,in:0...99)
            Stepper(t("Rounds","Runden")+" · \(rounds)",value:$rounds,in:1...10)
            Stepper(t("Buy","Kaufen")+" · \(purchase)g",value:$purchase,in:0...99)
            ForEach(0..<4,id:\.self) { i in
                let titles = [t("Save","Sparen"),t("Buy","Kaufen"),"XP","Roll"]
                let amount = [0,purchase,table.levelCost,table.budget/2*2][i]
                let values = table.project(spending:amount,income:income,rounds:rounds)
                Text(titles[i]+" −\(amount)g · "+(values.isEmpty ? "—" : values.map{String($0)}.joined(separator:" → ")))
            }
            Text(t("Standard interest before income. No streak or augment bonuses.","Standardzinsen vor Einkommen. Ohne Serien- oder Augment-Boni.")).font(.caption)
        }
    }

    private var economy:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack { number("Gold",\.gold,0...999); number("Reserve",\.reserve,0...999) }
            number(t("XP to level","XP bis Level"),\.xp,0...500)
            if table.level < 10 {
                Text("Level \(table.level+1) · \(table.levelCost)g · \(t("Interest","Zinsen")) +\(table.interest(spending:table.levelCost))g")
            }
            projection
            Text(t("Save","Sparen")+" +\(table.interest(spending:0))g · \(table.budget/2) rolls · +\(table.interest(spending:table.budget/2*2))g")
            Picker(t("Target","Ziel"),selection:bind(\.target)) {
                Text("—").tag("")
                ForEach(catalog.units) { Text($0.name).tag($0.id) }
            }
            if let u = unit(table.target) {
                Text("\(u.name) · \(u.cost)g · ×\(table.copies(u.id))")
                let key = table.level*100+u.cost
                let rate = table.odds[key] ?? 0
                Stepper(t("Shop rate","Shop-Chance")+" \(rate)%",value:Binding(get:{rate},set:{v in change{$0.odds[key] = v}}),in:0...100)
                HStack { number("Pool",\.pool,0...999); number(t("Copies","Kopien"),\.remaining,0...999) }
                Stepper(t("Target copies","Gesuchte Kopien")+" ×\(desired)",value:$desired,in:1...9)
                if let p = table.probability(copies:desired,rate:rate,budget:table.budget,pool:table.pool,available:table.remaining) {
                    Text("≥\(desired) \(u.name) · "+p.formatted(.percent.precision(.fractionLength(1)))).bold()
                }
                Text(t("Estimate only. Enter the displayed cost-tier rate, estimated tier pool and target copies. Assumes independent slots, fixed pool, no purchase costs.",
                       "Schätzung aus eingegebener Shop-Chance der Kostenstufe, Pool und übrigen Kopien. Unabhängige Plätze, konstanter Pool, ohne Kaufkosten.")).font(.caption)
            }
            if let deck { Text(deck.plan).foregroundStyle(.mint) }
            let n = table.copies(table.target)
            if n > 0 {
                Text(table.budget < 2 ? t("Hold to protect your reserve.","Sparen, um die Reserve zu halten.") :
                    (n == 2 || n == 8 ? t("One copy short. Compare rolls up to your reserve.","Eine Kopie fehlt. Rolls bis zur Reserve vergleichen.") :
                     t("Compare an extra slot against more shops.","Zusätzlichen Platz mit weiteren Shops vergleichen.")))
            }
        }
    }
    @ViewBuilder private var pivot:some View {
        if let deck {
            Text(deck.name).bold()
            Picker(t("Compare","Vergleich"),selection:bind(\.compare)) {
                Text("—").tag("")
                ForEach(book.decks) { Text($0.name).tag($0.id) }
            }
            if let other = book.decks.first(where:{$0.id == table.compare}) {
                ForEach(table.pivot(deck,other:other),id:\.self) { Text($0) }
            }
            Picker("Item",selection:$item) {
                Text("—").tag("")
                ForEach(catalog.items) { Text($0.name).tag($0.name) }
            }
            if !item.isEmpty {
                ForEach(book.decks.filter{$0.units.contains { $0.items.contains(item) }}) { d in
                    Text(d.name+" · "+d.units.filter { $0.items.contains(item) }.map(\.name).joined(separator:", "))
                }
            }
            Text(t("Core dependencies","Kerneinheiten")).bold()
            ForEach(deck.core) { m in Text(m.title+" · "+m.items.joined(separator:", ")) }
        } else { Text(t("Select a comp first.","Zuerst eine Comp auswählen.")) }
    }
    @ViewBuilder private var optimization:some View {
        let next = table.proposal(catalog,deck:deck)
        Picker(t("Formation example","Beispielformation"),selection:$scenario) {
            Text("—").tag(0)
            Text(t("Area damage","Flächenschaden")).tag(1)
            Text(t("Divers","Taucher")).tag(2)
            Text(t("Heavy front","Starke Front")).tag(3)
        }.onChange(of:scenario) { _,value in
            change { $0.spread = value == 1; $0.guardCarry = value == 2; $0.stack = value == 3 }
        }
        Picker("Augment",selection:$augment) {
            Text("—").tag("")
            ForEach(catalog.augments) { Text($0.name).tag($0.id) }
        }
        if let effect = catalog.augments.first(where: { $0.id == augment }), let desc = effect.detail {
            Text(desc)
            let links = (catalog.traits + catalog.items.map(\.name)).filter { $0.count > 3 && desc.localizedCaseInsensitiveContains($0) }
            Text(links.joined(separator:" · ")).foregroundStyle(.mint)
        }
        Picker(t("Emblem","Emblem"),selection:bind(\.emblem)) {
            Text("—").tag("")
            ForEach(catalog.traits,id:\.self) { Text($0).tag($0) }
        }
        HStack {
            Toggle(t("Mirror","Spiegeln"),isOn:bind(\.mirror))
            Toggle(t("Spread","Verteilen"),isOn:bind(\.spread))
        }
        Text(t("Original","Eigener Entwurf")).bold()
        grid(table,editing:false)
        if table.cells.count > table.count+9 { Text(t("Too many units for bench and board.","Zu viele Einheiten für Bank und Feld.")) }
        else {
            Text(t("Example · stars, frontline, core units and trait levels","Beispiel · Sterne, Front, Kernteam und Trait-Stufen")).bold().foregroundStyle(.mint)
            grid(next,editing:false)
            let before = table.traits(catalog)
            let after = next.traits(catalog)
            ForEach(Set(before.keys).union(after.keys).sorted(),id:\.self) { trait in
                if before[trait] != after[trait] {
                    Text(catalog.progress(trait,before[trait] ?? 0)+" → "+catalog.progress(trait,after[trait] ?? 0))
                }
            }
            Text(t("Items follow the selected comp first, then role examples. Equipped items stay put.",
                   "Items folgen zuerst der Comp, dann der Rolle. Getragene Items bleiben zugeordnet.")).font(.caption)
            if !next.bag.isEmpty { TFTStrip(names:next.bag) }
            ForEach(next.field,id:\.self) { i in
                if let p = next.cells[i], let u = unit(p.unit) {
                    let source = table.cells.first(where:{ $0.value.id == p.id })?.key ?? i
                    HStack {
                        Text((source >= 28 ? "+ " : "") + u.name + " → \(i/7+1),\(i%7+1) · " + (u.role ?? ""))
                        TFTStrip(names:p.items)
                    }
                }
            }
            Text(t("Bench","Bank")+" · "+(28..<37).compactMap{ next.cells[$0].flatMap{unit($0.unit)?.name} }.joined(separator:", "))
        }
    }
}
