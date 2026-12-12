import Foundation

/// Sanitizes podcast show-notes HTML: strips scripts, event handlers and dangerous URLs.
public enum HTMLSanitizer {
    public static func sanitize(_ html: String) -> String {
        var s = html
        // Remove script/style blocks entirely.
        s = s.replacingOccurrences(of: "(?is)<script[^>]*>.*?</script>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?is)<style[^>]*>.*?</style>", with: "", options: .regularExpression)
        // Remove event handler attributes (onclick=, onload=, …).
        s = s.replacingOccurrences(of: "(?i)\\son\\w+\\s*=\\s*(\"[^\"]*\"|'[^']*')", with: "", options: .regularExpression)
        // Neutralize javascript: URLs.
        s = s.replacingOccurrences(of: "(?i)javascript\\s*:", with: "", options: .regularExpression)
        return s
    }
}
