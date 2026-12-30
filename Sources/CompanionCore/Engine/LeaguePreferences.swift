import Foundation

/// Inspect just the selected UI keys. Never retain entire files or write to League.
package struct LeaguePreferences: Sendable, Equatable {
    package var mapLeft: Bool?
    package var scale: Double?
    package var hud: Double?
    package var keys = [String:String]()
    package var signature = ""
    package var found:Bool { mapLeft != nil || scale != nil || hud != nil || !keys.isEmpty }

    package init(config:String = "", input:String = "", persisted:Data = Data()) {
        var values = [String:String]()
        func scan(_ raw:Any, _ depth:Int) {
            guard depth < 10 else { return }
            if let items = raw as? [Any] {
                for item in items { scan(item, depth+1) }
            } else if let dict = raw as? [String:Any] {
                if let name = dict["name"] as? String {
                    values[name.lowercased()] = dict["value"] as? String ?? (dict["value"] as? NSNumber)?.stringValue
                }
                for k in ["files","sections","settings"] {
                    if let item = dict[k] { scan(item,depth+1) }
                }
            }
        }
        if let root = try? JSONSerialization.jsonObject(with:persisted) { scan(root,0) }
        // game.cfg and input.ini reflect explicit local overrides.
        for text in [config,input] {
            for line in text.split(whereSeparator:\.isNewline) {
                let fields = line.split(separator:"=",maxSplits:1,omittingEmptySubsequences:false)
                if fields.count == 2 {
                    values[fields[0].trimmingCharacters(in:.whitespaces).lowercased()] = fields[1].trimmingCharacters(in:.whitespaces)
                }
            }
        }
        func number(_ k:String) -> Double? {
            guard let raw = values[k], let n = Double(raw), (0...2).contains(n) else { return nil }
            return n
        }
        if let raw = values["flipminimap"]?.lowercased(), ["0","1","true","false"].contains(raw) {
            mapLeft = raw == "1" || raw == "true"
        }
        scale = number("minimapscale")
        hud = number("globalscale")
        signature = ["width","height","windowmode","minimapscale","globalscale","flipminimap"].map {
            values[$0].flatMap(Double.init).flatMap { $0.isFinite ? String($0) : nil } ?? "-"
        }.joined(separator:"_")
        for (binding,event) in ["Scoreboard":"evtHoldShowScoreBoard","Toggle":"evtShowScoreBoard","Shop":"evtOpenShop",
            "Ward":"evtPlayerPingAreaIsWarded","Missing":"evtPlayerPingMIA","Danger":"evtPlayerPingRadialDanger",
            "Vision":"evtPlayerPingVisionNeeded","Clear":"evtPlayerPingVisionCleared"] {
            guard let raw = values[event.lowercased()] else { continue }
            // Only direct, unmodified bindings. A chord or a radial menu is ambiguous.
            for part in raw.uppercased().split(separator:",") {
                let k = part.trimmingCharacters(in:.whitespaces)
                guard k.hasPrefix("["), k.hasSuffix("]") else { continue }
                let key = String(k.dropFirst().dropLast())
                if key == "TAB" || key == "SPACE" || (key.count == 1 && "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".contains(key)) {
                    keys[binding] = key
                    break
                }
            }
        }
    }
}
