/// No fallback to the play screen, even during a display hotplug or a fullscreen transition.
package enum CompanionDisplay {
    package static func target(_ preference: String, screens: [String], league: String?) -> String? {
        guard !preference.isEmpty, let league, screens.contains(league) else { return nil }
        let candidates = screens.filter { $0 != league }
        if preference == "auto" { return candidates.first }
        return candidates.contains(preference) ? preference : nil
    }
}
