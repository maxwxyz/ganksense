import Foundation

/// A change is "newly visible", never asserted to be an unseen shop visit. Only
/// compare consecutive complete samples. Ignore reordering, sales and recipes
/// that replace a component in the same sample.
struct PurchaseChanges {
    private var inventories = [String:[Int]]()
    private var previousTime:Double?
    private var seen = [String:Double]()
    private(set) var fresh = [String:[Int]]()
    mutating func observe(_ current:[String:[Int]],at time:Double) {
        defer { previousTime = time; inventories = current }
        guard let last = previousTime, (0...3).contains(time-last) else {
            fresh = [:]; seen = [:]; return
        }
        fresh = fresh.filter { current[$0.key] != nil && time-(seen[$0.key] ?? 0) <= 90 }
        for (champion,now) in current {
            guard let before = inventories[champion], before != now else { continue }
            var delta = now
            for id in before {
                guard let i = delta.firstIndex(of:id) else {
                    delta = []; fresh[champion] = nil; break
                }
                delta.remove(at:i)
            }
            if !delta.isEmpty { fresh[champion] = delta; seen[champion] = time }
        }
    }
}

enum GuideMath {
    /// Summoner's Rift, 26.24, https://wiki.leagueoflegends.com/en-us/Armor
    /// Raw effective HP, ignoring shields, penetration, true damage and passives.
    static func health(_ hp:Double,_ resist:Double) -> Int? {
        guard (0...1_000_000).contains(hp), (-10000...10000).contains(resist) else { return nil }
        return Int((hp*(resist >= 0 ? 1+resist/100 : 1/(2-100/(100-resist)))).rounded())
    }
}

package struct GuideCard: Identifiable,Equatable,Sendable {
    package let id:String
    package let title:String
    package let lines:[String]
    package init(_ id:String,_ title:String,_ lines:[String]) {
        self.id = id
        self.title = title
        self.lines = lines.filter { !$0.isEmpty }
    }
}

extension Coordinator {
    package func leagueGuides() -> [GuideCard] {
        let de = uiLanguage == "de"
        func t(_ en:String,_ german:String) -> String { de ? german : en }
        var result = [GuideCard]()
        func add(_ id:String,_ name:String,_ title:String,_ lines:[String?]) {
            result.append(GuideCard(id,t(name,title),lines.compactMap{$0}))
        }
        let game = snapshot
        let mine = game?.me
        let role = mine?.position.flatMap(Role.init(livePosition:))
        let analysis = game.flatMap { roleAnalysis($0) }
        let next = displaySuggestion
        let foes = game?.enemies ?? []
        let us = [mine].compactMap{$0} + (game?.allies ?? [])
        let epic = buffReadings.filter { ["Dragon","Elder","Baron"].contains($0.label) }
        let time = epic.map { $0.label + " " + $0.clock }.joined(separator:" · ")
        let gold = game?.activePlayer?.currentGold.flatMap { (0...1_000_000).contains($0) ? Int($0) : nil }
        let buy = next.map { $0.next.name + " · " + ($0.costRemaining == 0 ? "✓" : "−\($0.costRemaining)g") }
        func tags(_ player:Player) -> [String] {
            Self.champion(of:player,in:championCatalog)?.tags ?? []
        }
        func bot(_ p:Player) -> Bool {
            let r = p.position.flatMap(Role.init(livePosition:))
            return r == .adc || r == .support
        }
        func pair(_ players:[Player]) -> String? {
            let duo = players.filter(bot)
            guard duo.count == 2, let support = duo.first(where: { $0.position.flatMap(Role.init(livePosition:)) == .support }) else { return nil }
            let plan = tags(support).contains("Tank") ? t("engage · short reach","Engage · kurze Reichweite") :
                tags(support).first == "Mage" ? t("poke · avoid all-in","Poke · anfällig für Engage") :
                t("check peel and sustain","Schutz und Heilung prüfen")
            return duo.map(\.championName).joined(separator:" + ") + " · " + plan
        }
        add("duo","Bot duos","Bot-Duos",[pair(us),pair(foes)])
        let fresh = session?.purchases.fresh ?? [:]
        let changes = foes.compactMap { p -> String? in
            guard p.position.flatMap(Role.init(livePosition:)) == role || (mine.map(bot) == true && bot(p)),
                  let ids = fresh[p.championID] else { return nil }
            let names = ids.compactMap { id in localItemNames[id] ?? itemCatalog?.item(id)?.name }
            return names.isEmpty ? nil : p.championName+" + "+names.joined(separator:", ")
        }
        add("inventory","Newly visible","Neu sichtbar",changes)
        add("recall","Recall","Rückruf",[gold.map{"\($0)g"},buy,time])
        // Qualitative examples, not timers. League champion pages and
        // https://wiki.leagueoflegends.com/en-us/Crowd_control (SR, 26.24).
        let cc:[String:(String,Int)] = [
            "Morgana":("Q",0),"Lux":("Q",0),"Nautilus":("AA",0),"Leona":("E",0),"Jhin":("W",0),
            "Ashe":("R",1),"Annie":("Passive",1),"Amumu":("Q",1),"Vayne":("E + wall",1),
            "Malzahar":("R",2),"Warwick":("R",2),"Skarner":("R",2),
            "Alistar":("Q",3),"Yasuo":("Q3",3),"Malphite":("R",3),"Blitzcrank":("E",3),
            "Rakan":("W",3),"Janna":("Q",3),"Chogath":("Q",3),"Thresh":("E",3),
            "Ahri":("E",4),"Seraphine":("R",4),"Rammus":("E",5),"Fiddlesticks":("Q",6)]
        let effects = de ? ["Festhalten","Betäubung","Unterdrückung","Verlagerung","Bezauberung","Spott","Furcht"] :
                           ["Root","Stun","Suppression","Displacement","Charm","Taunt","Fear"]
        let dangers = foes.compactMap { p -> (String,Int)? in
            guard let (spell,kind) = cc[p.championID] else { return nil }
            return (p.championName+" "+spell+" · "+effects[kind],kind)
        }
        add("threats","Key abilities","Gefahren",dangers.map{$0.0} + [analysis?.risk])
        add("peel","Peel / engage","Schutz / Engage",[analysis?.summary,laneGuide?.focus,
            threat?.heavyCC == true ? t("Who can follow if the first ally is stopped?","Wer kann folgen, wenn der erste Angriff gestoppt wird?") :
            t("Can the back line reach the same target?","Erreicht die hintere Reihe dasselbe Ziel?")])
        add("wards","Vision","Sicht",(laneGuide?.wards ?? []) + [laneGuide?.controlWard])
        // Riot Data Dragon 16.24, Summoner's Rift support quest item chain.
        let stages = [3865,3866,3867,3869,3870,3871,3876,3877]
        let quest = mine?.items.first { stages.contains($0.itemID) }
        add("quest","Support quest","Support-Quest",[quest.flatMap{$0.displayName ?? itemCatalog?.item($0.itemID)?.name},
            quest.map { $0.itemID == 3865 ? t("Next · Runic Compass","Danach · Runenkompass") :
                $0.itemID == 3866 ? t("Next · Bounty of Worlds","Danach · Weltenatlas-Upgrade") :
                $0.itemID == 3867 ? t("Upgrade choice","Upgrade wählen") : t("Upgraded","Aufgewertet") }])
        add("roam","Roam","Roam",[laneGuide?.reason,
            t("Crash → river vision → mid. Can your partner farm safely?","Crash → Flusssicht → Mitte. Kann dein Partner sicher farmen?"),
            t("On a bounce, check the return path first.","Bei Rücklauf zuerst den Rückweg prüfen.")])
        func frontline(_ players:[Player]) -> String {
            players.filter { tags($0).contains("Tank") || tags($0).contains("Fighter") }.map(\.championName).joined(separator:", ")
        }
        add("fight","Front & damage","Front und Schaden",[teamPlan.map{frontline(us)+" · "+$0.ourMix},
            teamPlan.map{frontline(foes)+" · "+$0.theirMix},analysis?.risk])
        add("links","Item interactions","Zusammenspiel",[teamPlan?.why,analysis?.trade]+(teamPlan?.priorities ?? []))
        add("trainer","Practice focus","Übungsziel",[patterns?.reviewLine,patterns?.suggestion?.text,loadingPlan])
        add("level","Duo level 2","Duo Stufe 2",[t("First wave plus next melee minions with shared XP. Missed XP or an extra ally can delay it.","Erste Welle und nächste Nahkämpfer mit geteilter EP. Verpasste EP oder ein weiterer Verbündeter verzögern Stufe 2."),
            (us+foes).filter(bot).map { $0.championName+" L\($0.level)" }.joined(separator:" · ")])
        let matrix = dangers.map { name,kind in
            name + " → " + (kind == 2 ? "QSS" : kind == 3 ? t("no cleanse","nicht entfernbar") : "Cleanse / QSS / Mikael")
        }
        add("cc","CC examples","Kontrolleffekte",matrix + [t("Spell shield before blockable hits. Displacement cannot be cleansed.","Zauberschild vor blockbaren Treffern. Verlagerung bleibt bestehen.")])
        var parts = [ItemRef]()
        if let catalog = itemCatalog,let next,let mine {
            parts = ShoppingPlan.components(target:next.next.id,catalog:catalog,inventory:mine.items.map(\.itemID))
        }
        let basket = ShopBudget(parts,gold:gold ?? 0)
        var durability = [String]()
        if let stats = game?.activePlayer?.championStats, let hp = stats.maxHealth, let armor = stats.armor, let mr = stats.magicResist {
            func ehp(_ set:[ItemRef]) -> String? {
                let items = set.compactMap { itemCatalog?.item($0.id) }
                func sum(_ mod:String) -> Double { items.reduce(0){ $0 + ($1.stats[mod] ?? 0) } }
                let h = hp + sum("FlatHPPoolMod")
                guard let physical = GuideMath.health(h,armor+sum("FlatArmorMod")),
                      let magic = GuideMath.health(h,mr+sum("FlatSpellBlockMod")) else { return nil }
                return "\(physical) / \(magic)"
            }
            if let now = ehp([]) { durability.append(now) }
            for set in [basket.purchase,basket.alternative] where !set.isEmpty {
                if let value = ehp(set) { durability.append(set.map(displayItem).joined(separator:"+")+" · "+value) }
            }
            durability.append(t("Physical / magic · flat stats, no penetration","Physisch / magisch · Basiswerte ohne Durchdringung"))
        }
        add("hp","Effective HP","Effektive LP",durability)
        let costs = [basket.purchase,basket.alternative].filter{!$0.isEmpty}.map { set in
            set.map(displayItem).joined(separator:" + ")+" · \(set.reduce(0){$0+$1.cost})g"
        }
        add("budget","Buy options","Kaufoptionen",costs + [teamPlan?.why])
        add("counters","Counters","Konter",[buy]+(next?.reasons ?? [])+matrix)
        add("wave","Wave examples","Wellenbeispiele",[
            t("Freeze ◀ ●● / ○○○ · thin near tower","Freeze ◀ ●● / ○○○ · am Turm ausdünnen"),
            t("Slow push ●●● / ○○ · last hits","Langsam ●●● / ○○ · letzte Treffer"),
            t("Crash ●●● ▶ ▣ → bounce ◀","Crash ●●● ▶ ▣ → Rücklauf ◀")])
        add("match","Matchup","Gegenspieler",[analysis?.matchup,analysis?.trade,analysis?.risk])
        let fit = champSelectInfo.flatMap { info in championCatalog.map { DraftSynergy.lines(info,catalog:$0,german:de) } } ?? []
        add("draft","Draft","Auswahl",fit)
        let alive = "\(us.filter{!$0.isDead}.count) vs \(foes.filter{!$0.isDead}.count)"
        let respawns = (us+foes).filter { $0.isDead && (1...999).contains($0.respawnTimer) }
            .map { $0.championName+" \(Int(ceil($0.respawnTimer)))s" }.joined(separator:" · ")
        add("prepare","Objective","Vorbereitung",[time,alive,respawns,buy,mapBook.notes.last(where:{$0.kind == .ward})?.label])
        add("power","Milestones","Stärkespitzen",foes.filter { $0.position.flatMap(Role.init(livePosition:)) == role }.map {
            $0.championName+" L\($0.level) · "+(tags($0).contains("Marksman") ?
                t("Check completed damage items","Fertige Schadensitems prüfen") :
                t("Check level and ultimate access before trading","Vor dem Tausch Level und Ult-Zugang prüfen"))
        })
        return result
    }
}
