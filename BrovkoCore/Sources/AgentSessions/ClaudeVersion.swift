public struct ClaudeVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
    public var major: Int
    public var minor: Int
    public var patch: Int

    public init(_ major: Int, _ minor: Int, _ patch: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    /// Finds the version in a name such as "2.1.322" or "anthropic.claude-code-2.1.251-darwin-arm64".
    public init?(in name: String) {
        guard
            let match = name.firstMatch(of: /(?:^|[^0-9.])(\d{1,6})\.(\d{1,6})\.(\d{1,6})(?:$|[^0-9.])/),
            let major = Int(match.1), let minor = Int(match.2), let patch = Int(match.3)
        else { return nil }
        self.init(major, minor, patch)
    }

    public var description: String { "\(major).\(minor).\(patch)" }

    public static func < (one: ClaudeVersion, other: ClaudeVersion) -> Bool {
        (one.major, one.minor, one.patch) < (other.major, other.minor, other.patch)
    }
}
