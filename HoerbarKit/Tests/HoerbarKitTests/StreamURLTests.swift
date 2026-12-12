import Testing
import Foundation
@testable import HoerbarKit

struct StreamURLTests {
    private let server = URL(string: "https://abs.example")!

    @Test func relativeContentURLResolvesAgainstServerWithToken() {
        let url = StreamURL.authenticated(serverURL: server, contentUrl: "/api/items/abc/file/123", accessToken: "tok")
        #expect(url.absoluteString == "https://abs.example/api/items/abc/file/123?token=tok")
    }

    @Test func existingQueryItemsArePreservedAndTokenIsURLEncoded() {
        let url = StreamURL.authenticated(serverURL: server, contentUrl: "/api/items/abc/file/123?foo=bar", accessToken: "tok en")
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(items.map(\.name) == ["foo", "token"])
        #expect(items.first { $0.name == "token" }?.value == "tok en")
        #expect(items.first { $0.name == "foo" }?.value == "bar")
    }

    @Test func absoluteContentURLIsKeptAndGetsToken() {
        let url = StreamURL.authenticated(serverURL: server, contentUrl: "https://cdn.example/f/1", accessToken: "t")
        #expect(url.host == "cdn.example")
        #expect(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains { $0.name == "token" && $0.value == "t" } == true)
    }

    @Test func nilOrEmptyTokenLeavesURLWithoutToken() {
        #expect(StreamURL.authenticated(serverURL: server, contentUrl: "/api/items/abc/file/1", accessToken: nil).absoluteString == "https://abs.example/api/items/abc/file/1")
        #expect(StreamURL.authenticated(serverURL: server, contentUrl: "/api/items/abc/file/1", accessToken: "").absoluteString == "https://abs.example/api/items/abc/file/1")
    }

    @Test func serverWithPathPrefixKeepsRelativeReference() {
        // A relative reference starting with "/" replaces the base path (RFC 3986) —
        // ABS serves the API at the root even when the web UI lives under /audiobookshelf.
        let prefixed = URL(string: "https://abs.example/audiobookshelf")!
        let url = StreamURL.authenticated(serverURL: prefixed, contentUrl: "/api/items/abc/file/1", accessToken: "t")
        #expect(url.absoluteString == "https://abs.example/api/items/abc/file/1?token=t")
    }
}
