import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// GitHub's "latest" endpoint excludes prereleases. Use the same public release feed as install.sh.
public enum UpdateCheck {
    public static let repository = releaseRepository(
        Bundle.main.object(forInfoDictionaryKey: "GankSenseReleaseRepository") as? String
    )

    static func releaseRepository(_ value: String?) -> String {
        guard let value, value.wholeMatch(of: /[A-Za-z0-9_-]+\/[A-Za-z0-9_-]+/) != nil else {
            return "5phc78tgzt-ctrl/ganksense"
        }
        return value
    }

    public static let manifestURL = URL(string: "https://api.github.com/repos/\(repository)/releases?per_page=1")!
    public static let command = "curl -fsSL https://raw.githubusercontent.com/\(repository)/main/scripts/install.sh | bash"

    private struct Release: Decodable {
        let tag_name: String
        let draft: Bool
        let assets: [Asset]
        struct Asset: Decodable { let name: String }
    }

    public static func latestVersion(session: URLSession = URLSession(configuration: .ephemeral)) async -> String? {
        var request = URLRequest(url: manifestURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue(AppInfo.bundleID, forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return version(in: data)
    }

    static func version(in data: Data) -> String? {
        guard let release = try? JSONDecoder().decode([Release].self, from: data).first,
              !release.draft, release.tag_name.first == "v",
              release.assets.contains(where: { $0.name == "ganksense.zip" }),
              release.assets.contains(where: { $0.name == "ganksense.zip.sha256" }) else { return nil }
        let value = String(release.tag_name.dropFirst())
        guard let parsed = parts(value), parsed.core.count == 3 else { return nil }
        return value
    }

    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        guard let a = parts(candidate), let b = parts(current) else { return false }
        let count = max(a.core.count, b.core.count)
        let lhs = a.core + Array(repeating: 0, count: count - a.core.count)
        let rhs = b.core + Array(repeating: 0, count: count - b.core.count)
        if lhs != rhs { return rhs.lexicographicallyPrecedes(lhs) }
        guard let old = b.preview else { return false }
        return a.preview.map { $0 > old } ?? true
    }

    private static func parts(_ value: String) -> (core: [Int], preview: Int?)? {
        func number(_ s: Substring) -> Int? {
            s.allSatisfy { $0.isASCII && $0.isNumber } ? Int(s) : nil
        }
        let halves = value.components(separatedBy: "-preview.")
        guard halves.count <= 2 else { return nil }
        let pieces = halves[0].split(separator: ".", omittingEmptySubsequences: false)
        let core = pieces.compactMap(number)
        guard (1...4).contains(pieces.count), pieces.count == core.count else { return nil }
        if halves.count == 1 { return (core, nil) }
        guard let preview = number(halves[1][...]) else { return nil }
        return (core, preview)
    }
}
