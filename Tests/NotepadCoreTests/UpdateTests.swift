import Foundation
import Testing
@testable import NotepadCore

@Suite struct AppVersionTests {
    @Test func parsesReleaseAndTag() {
        #expect(AppVersion("0.4.0")?.description == "0.4.0")
        #expect(AppVersion("v1.12.3")?.description == "1.12.3")
        #expect(AppVersion("0.4.0")?.isDevelopmentBuild == false)
    }

    @Test func keepsTheDevelopmentSuffixApart() {
        let version = AppVersion("0.4.0-3-gabc1234-dirty")
        #expect(version?.description == "0.4.0")
        #expect(version?.suffix == "-3-gabc1234-dirty")
        #expect(version?.isDevelopmentBuild == true)
    }

    @Test func rejectsOtherText() {
        #expect(AppVersion("0.4") == nil)
        #expect(AppVersion("0.4.x") == nil)
        #expect(AppVersion("") == nil)
    }

    @Test func comparesNumbersNotText() {
        #expect(AppVersion("0.10.0")! > AppVersion("0.9.9")!)
        #expect(AppVersion("1.0.0")! > AppVersion("0.99.0")!)
        #expect(AppVersion("0.4.0-2-gabc")! == AppVersion("0.4.0")!)
    }
}

@Suite struct ReleaseTests {
    let json = """
    {"tag_name": "v0.5.0", "html_url": "https://github.com/gyuwon/not-notepad/releases/tag/v0.5.0",
     "body": "### Added\\r\\n\\r\\n- Updates.\\r\\n\\r\\n---\\r\\n**Install**: open the disk image.",
     "assets": [
       {"name": "Not-Notepad-0.5.0.zip", "browser_download_url": "https://example.com/a.zip"},
       {"name": "Not-Notepad-0.5.0.dmg", "browser_download_url": "https://example.com/a.dmg"}
     ]}
    """

    @Test func decodesTheLatestRelease() throws {
        let release = try JSONDecoder().decode(Release.self, from: Data(json.utf8))
        #expect(release.version?.description == "0.5.0")
        #expect(release.diskImage?.url.absoluteString == "https://example.com/a.dmg")
        #expect(release.changes == "### Added\n\n- Updates.")
    }

    @Test func aReleaseWithoutADiskImageHasNone() throws {
        let zipOnly = #"{"tag_name": "v0.4.0", "html_url": "https://e.com", "body": null, "assets": [{"name": "a.zip", "browser_download_url": "https://e.com/a.zip"}]}"#
        let release = try JSONDecoder().decode(Release.self, from: Data(zipOnly.utf8))
        #expect(release.diskImage == nil)
        #expect(release.changes == "")
    }
}
