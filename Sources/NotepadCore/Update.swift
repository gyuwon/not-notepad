import Foundation

/// A release version such as 0.4.0. Builds between releases carry a suffix
/// (0.4.0-3-gabc1234, -dirty), which is kept apart from the number.
public struct AppVersion: Comparable, CustomStringConvertible, Sendable {
    public let major: Int
    public let minor: Int
    public let patch: Int
    /// Whatever follows the number, such as "-3-gabc1234-dirty"; empty for a release.
    public let suffix: String

    public init?(_ string: String) {
        var text = Substring(string)
        if text.hasPrefix("v") { text = text.dropFirst() }
        let number = text.prefix { $0 != "-" }
        let parts = number.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count == 3, let major = parts[0], let minor = parts[1], let patch = parts[2] else { return nil }
        self.major = major
        self.minor = minor
        self.patch = patch
        suffix = String(text.dropFirst(number.count))
    }

    /// A build made from commits after a release, or with uncommitted changes.
    public var isDevelopmentBuild: Bool { !suffix.isEmpty }

    public var description: String { "\(major).\(minor).\(patch)" }

    /// Compares the numbers only, so a development build counts as its release.
    public static func < (a: AppVersion, b: AppVersion) -> Bool {
        (a.major, a.minor, a.patch) < (b.major, b.minor, b.patch)
    }

    public static func == (a: AppVersion, b: AppVersion) -> Bool {
        (a.major, a.minor, a.patch) == (b.major, b.minor, b.patch)
    }
}

/// The parts of a GitHub release (GET /repos/{owner}/{repo}/releases/latest) the updater uses.
public struct Release: Decodable, Sendable {
    public struct Asset: Decodable, Sendable {
        public let name: String
        public let url: URL

        enum CodingKeys: String, CodingKey {
            case name
            case url = "browser_download_url"
        }
    }

    public let tag: String
    public let notes: String
    public let page: URL
    public let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tag = "tag_name"
        case notes = "body"
        case page = "html_url"
        case assets
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tag = try container.decode(String.self, forKey: .tag)
        notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        page = try container.decode(URL.self, forKey: .page)
        assets = try container.decode([Asset].self, forKey: .assets)
    }

    public var version: AppVersion? { AppVersion(tag) }

    /// The disk image the app installs from. Releases before 0.5.0 shipped a zip and have none.
    public var diskImage: Asset? { assets.first { $0.name.lowercased().hasSuffix(".dmg") } }

    /// The notes without the install instructions release.sh appends after a "---" line.
    public var changes: String {
        let lines = notes.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        let end = lines.lastIndex { $0.trimmingCharacters(in: .whitespaces) == "---" } ?? lines.endIndex
        return lines[..<end].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
