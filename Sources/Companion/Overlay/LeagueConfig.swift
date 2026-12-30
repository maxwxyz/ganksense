import Foundation
import CompanionCore

enum LeagueConfig {
    // Limit discovery to known game configuration locations. No keychain or command-line access.
    nonisolated static func read() -> LeaguePreferences? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var roots = ["/Applications",home+"/Applications","/Applications/Riot Games",
                     "/Users/Shared/Riot Games",home+"/Applications/Riot Games"].map {
            $0+"/League of Legends.app/Contents/LoL"
        }
        roots += ["/Users/Shared/Riot Games/League of Legends",home+"/Library/Application Support/League of Legends",
                  home+"/Library/Application Support/Riot Games/League of Legends"]
        for root in roots {
            for name in ["/Config/","/Game/Config/"] {
                func readFile(_ file:String) -> Data {
                    let url = URL(fileURLWithPath:root+name+file)
                    guard let info = try? url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]),
                          info.isRegularFile == true, info.isSymbolicLink != true,
                          let size = info.fileSize, size < 8_388_608 else { return Data() }
                    return (try? Data(contentsOf:url)) ?? Data()
                }
                let candidate = LeaguePreferences(config:String(decoding:readFile("game.cfg"),as:UTF8.self),
                    input:String(decoding:readFile("input.ini"),as:UTF8.self),persisted:readFile("PersistedSettings.json"))
                if candidate.found { return candidate }
            }
        }
        return nil
    }
}

extension AppModel {
    var resolvedHUDKeys:[String:Int] {
        var result = coordinator.settings.shortcutKeys
        if let prefs = leaguePreferences, coordinator.settings.readLeagueSettings {
            for key in ["Shop","Scoreboard","Toggle"] where result[key] == nil {
                result[key] = HUDKeys.keys.first { $0.name.uppercased() == prefs.keys[key] }?.code
            }
        }
        return result
    }
    var detectedKeys:String {
        guard let prefs = leaguePreferences, coordinator.settings.readLeagueSettings else { return "—" }
        return prefs.keys.keys.sorted().map { $0 + " " + (prefs.keys[$0] ?? "") }.joined(separator:" · ")
    }
}

import SwiftUI

struct MapSettings: View {
    let model:AppModel
    var inGame = false
    var body: some View {
        VStack(alignment:.leading,spacing:7) {
            Toggle("Read League settings locally",isOn:model.setting(\.readLeagueSettings))
            if model.coordinator.settings.readLeagueSettings {
                Text("Detected at game start").font(.caption)
                Text(verbatim:model.detectedKeys).font(.caption.monospaced()).fixedSize(horizontal:false,vertical:true)
                if let prefs = model.leaguePreferences {
                    Text(verbatim:"HUD ×\(prefs.hud.map { String($0) } ?? "—") · Map ×\(prefs.scale.map { String($0) } ?? "—") " +
                         (prefs.mapLeft.map { $0 ? "←" : "→" } ?? ""))
                }
                Button("Use League keys for shop and scoreboard") {
                    var s = model.coordinator.settings
                    s.shortcutKeys.removeValue(forKey:"Shop")
                    s.shortcutKeys.removeValue(forKey:"Scoreboard")
                    model.coordinator.updateSettings(s)
                }
                Toggle("Mark my direct ping keys on the minimap",isOn:model.setting(\.watchMinimapKeys))
            }
            Toggle("Show clickable map on Tab",isOn:model.setting(\.showTabMap))
            Text("Local marks only. Check the estimated border before using shortcuts.").font(.caption)
                .fixedSize(horizontal:false,vertical:true)
            if inGame {
                HStack {
                    Button("Check border") { model.showMapBorder?(false) }
                    Button("Set two corners") { model.showMapBorder?(true) }
                }
            }
            if model.coordinator.settings.mapProfiles[model.calibrationID] != nil {
                Button("Forget minimap position") {
                    var s = model.coordinator.settings
                    s.mapProfiles.removeValue(forKey:model.calibrationID)
                    model.coordinator.updateSettings(s)
                }
            }
        }.controlSize(.small)
    }
}
