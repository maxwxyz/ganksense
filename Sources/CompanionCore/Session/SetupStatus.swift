import Foundation

/// Session totals only. Never retain player data, URLs or response payloads.
public actor ProviderActivity {
    public static let shared = ProviderActivity()
    public private(set) var lastAnswer: Date?
    public private(set) var failed = false

    private var requests = 0
    private var hits = 0
    private var unusable = 0
    private var lastHTTP: Int?

    public var summary: String {
        var line = "\(requests) " + (requests == 1 ? "request" : "requests")
        line += " · \(hits) cache " + (hits == 1 ? "hit" : "hits")
        if unusable > 0 { line += " · \(unusable) unusable " + (unusable == 1 ? "reply" : "replies") }
        if failed, let lastHTTP { line += " · HTTP \(lastHTTP)" }
        return line
    }

    func started() { requests += 1 }
    func cached() { hits += 1 }
    func invalid() { unusable += 1 }

    func record(success: Bool, status: Int? = nil) {
        lastHTTP = status
        failed = !success
        if success { lastAnswer = Date() }
    }
}

public enum ConnectionState: String, Sendable {
    case absent = "Not running"
    case waiting = "Waiting for a response"
    case connected = "Connected"
    case unavailable = "No response"
}

public enum SetupStatus {
    public static func displayMode(_ mode: String?) -> String {
        guard let mode, !mode.isEmpty, mode.count <= 30, mode.utf8.allSatisfy({
            (65...90).contains($0) || (48...57).contains($0) || $0 == 95
        }) else { return "Unknown" }
        return mode
    }

    /// Use a fixed set of fields and a known mode list for clipboard output.
    public static func diagnostics(version: String, os: String, client: ConnectionState, live: ConnectionState,
                                   mode: String?, online: Bool, failed: Bool, windowFound: Bool) -> String {
        let known = ["CLASSIC", "PRACTICETOOL", "SWIFTPLAY", "ARAM", "ARAM_MAYHEM", "CHERRY", "URF", "TFT"]
        let value = mode.flatMap { known.contains($0) ? $0 : nil } ?? (mode == nil ? "None" : "Other")
        let provider = online ? (failed ? "Last request failed" : "Enabled") : "Off"
        return ["ganksense " + version, "macOS " + os, "Client " + client.rawValue, "Live " + live.rawValue,
                "Mode " + value, "OP.GG " + provider, windowFound ? "Game window found" : "Game window absent"]
            .joined(separator: "\n")
    }
}
