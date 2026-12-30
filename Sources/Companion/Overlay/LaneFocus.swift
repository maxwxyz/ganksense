import SwiftUI
import CompanionCore

extension View {
    func laneFocus(_ active: Bool) -> some View {
        self.background {
            if active {
                RoundedRectangle(cornerRadius:5).fill(LeagueTheme.gold.opacity(0.13))
                    .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(LeagueTheme.gold.opacity(0.8),lineWidth:1))
                    .overlay(alignment:.leading) { Capsule().fill(LeagueTheme.gold).frame(width:3).padding(.vertical,3) }
            }
        }
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

struct ResultStrip: View {
    let recent: ScoutRecent
    var body: some View {
        HStack(spacing:1) {
            ForEach(Array(recent.results.prefix(10).enumerated()),id:\.offset) { _,won in
                Text(verbatim:won ? "W" : "L").font(.system(size:10,weight:.bold,design:.monospaced))
                    .foregroundStyle(won ? LeagueTheme.teal : LeagueTheme.red)
            }
        }.fixedSize().help("Recent Rift results · newest first")
    }
}
