import Testing
@testable import CompanionCore

@Test func offersOnlyNewerVersions() {
    #expect(UpdateCheck.isNewer("0.10.0", than: "0.9.0"))
    #expect(UpdateCheck.isNewer("0.2.1", than: "0.2"))
    #expect(!UpdateCheck.isNewer("0.2.0", than: "0.2"))
    #expect(!UpdateCheck.isNewer("0.1.9", than: "0.2.0"))
    #expect(!UpdateCheck.isNewer("9.9.9-beta", than: "0.2.0"))
    #expect(!UpdateCheck.isNewer("9.9.9", than: "dev"))
}

@Test func updateChannelSupportsPublicPreviewsAndStableBuilds() {
    let feed = #"[{"tag_name":"v0.2.1-preview.10","draft":false,"assets":[{"name":"ganksense.zip"},{"name":"ganksense.zip.sha256"}]}]"#
    #expect(UpdateCheck.version(in: .init(feed.utf8)) == "0.2.1-preview.10")
    #expect(UpdateCheck.version(in: .init(#"[{"tag_name":"v0.2.2","draft":false,"assets":[]}]"#.utf8)) == nil)
    #expect(UpdateCheck.version(in: .init(#"[{"tag_name":"v0.2.1","draft":true,"assets":[{"name":"ganksense.zip"},{"name":"ganksense.zip.sha256"}]}]"#.utf8)) == nil)
    #expect(UpdateCheck.isNewer("0.2.1-preview.10", than: "0.2.1-preview.9"))
    #expect(UpdateCheck.isNewer("0.2.1", than: "0.2.1-preview.10"))
    #expect(!UpdateCheck.isNewer("0.2.1-preview.2", than: "0.2.1"))
    #expect(!UpdateCheck.isNewer("0.2.1-preview.2", than: "0.2.1-preview.2"))
    #expect(!UpdateCheck.isNewer("1.0.0-preview.bad", than: "0.2.1"))
    #expect(UpdateCheck.command.contains("\(UpdateCheck.repository)/main/scripts/install.sh"))
    #expect(UpdateCheck.manifestURL.path.contains("/repos/\(UpdateCheck.repository)/releases"))
}

@Test func releaseRepositoryComesFromTheBuild() {
    #expect(UpdateCheck.releaseRepository("maxwxyz/ganksense") == "maxwxyz/ganksense")
    #expect(UpdateCheck.releaseRepository("another-owner/ganksense") == "another-owner/ganksense")
    #expect(UpdateCheck.releaseRepository(nil) == "5phc78tgzt-ctrl/ganksense")
    #expect(UpdateCheck.releaseRepository("one/two/three") == UpdateCheck.releaseRepository(nil))
    #expect(UpdateCheck.releaseRepository("one/two | sh") == UpdateCheck.releaseRepository(nil))
}
