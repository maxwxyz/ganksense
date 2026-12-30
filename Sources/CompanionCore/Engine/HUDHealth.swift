import Foundation

/// A host may be between SwiftUI transactions. Require a second observation,
/// and never recreate windows continuously while the game covers them.
package struct HUDHealth {
    private var since: TimeInterval?
    private var repaired = false
    package init() {}
    package mutating func repair(mismatch: Bool, time: TimeInterval) -> Bool {
        guard mismatch else { since = nil; repaired = false; return false }
        guard let since else { self.since = time; return false }
        guard !repaired, time - since >= 0.6 else { return false }
        repaired = true
        return true
    }
}
