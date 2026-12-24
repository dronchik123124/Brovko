import Foundation

/// Takes the extras out of a title: "Song (Official Video) [Remastered 2011]" becomes "Song".
public enum TitleCleaner {
    private static let words = [
        "official", "video", "audio", "lyrics?", "lyric", "visuali[sz]er", "remaster(ed)?", "clip", "hd", "hq", "uhd", "4k", "8k",
        "m/?v", "explicit", "clean version", "feat\\.?", "ft\\.?", "featuring", "prod\\.?", "performance video",
        "офіційн\\S*", "відео", "кліп", "аудіо", "текст пісні", "прем'єра",
    ].joined(separator: "|")

    /// A pair of brackets with one of the words inside.
    private static let brackets = try! NSRegularExpression(
        pattern: "\\s*[(\\[][^()\\[\\]]*(?<![\\p{L}\\p{N}])(\(words))(?![\\p{L}\\p{N}])[^()\\[\\]]*[)\\]]", options: .caseInsensitive
    )
    /// " - 2011 Remaster" and "- Remastered 2011", the way Spotify writes them, or "| Official Video" from a video site.
    private static let tail = try! NSRegularExpression(
        pattern: "\\s+[-|]\\s+(\\d{4}\\s+)?(remaster(ed)?|official (music |lyric )?(video|audio))(\\s+\\d{4})?(\\s+version)?\\s*$",
        options: .caseInsensitive
    )

    public static func clean(_ title: String) -> String {
        var result = title
        for pattern in [brackets, tail] {
            result = pattern.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "")
        }
        result = result.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        // A song may be called "(Official Video)" and nothing else
        return result.isEmpty ? title : result
    }
}
