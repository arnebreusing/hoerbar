import Testing
@testable import HoerbarKit

struct HTMLSanitizerTests {
    @Test func stripsScriptTags() {
        let input = "<p>Hi</p><script>alert(1)</script><p>Bye</p>"
        let out = HTMLSanitizer.sanitize(input)
        #expect(!out.contains("script"))
        #expect(out.contains("Hi"))
        #expect(out.contains("Bye"))
    }

    @Test func stripsEventHandlers() {
        let input = "<a href=\"https://x.com\" onclick=\"evil()\">link</a>"
        let out = HTMLSanitizer.sanitize(input)
        #expect(!out.contains("onclick"))
        #expect(out.contains("https://x.com"))
    }

    @Test func neutralizesJavascriptURLs() {
        let input = "<a href=\"javascript:alert(1)\">x</a>"
        let out = HTMLSanitizer.sanitize(input)
        #expect(!out.lowercased().contains("javascript:"))
    }

    @Test func keepsNormalHTML() {
        let input = "<p>Hello <strong>world</strong></p>"
        #expect(HTMLSanitizer.sanitize(input) == input)
    }
}
