import Testing
import Foundation
@testable import HoerbarKit

struct ABSEpisodeDecodeTests {
    // Real shape from audiobooks.dev 2.38.0: publishedAt is epoch millis (number),
    // audioFile has no "id" key — decoding must not throw.
    @Test func decodesRealEpisodeShape() throws {
        let json = """
        {"id":"ep1","title":"T","subtitle":"s","description":"<p>notes</p>",
         "publishedAt":1792346508607,"duration":755.0,
         "audioFile":{"ino":"139003","duration":755.05,"mimeType":"audio/mpeg"}}
        """
        let ep = try JSONDecoder().decode(ABSEpisode.self, from: Data(json.utf8))
        #expect(ep.id == "ep1")
        #expect(ep.publishedAt != nil)
        #expect(ep.publishedAt?.hasPrefix("20") == true)
        #expect(ep.description == "<p>notes</p>")
        #expect(ep.audioFile?.id == nil)
        #expect(ep.audioFile?.mimeType == "audio/mpeg")
    }

    @Test func publishedAtAsISOStringStays() throws {
        let json = #"{"id":"ep2","title":"T","publishedAt":"2025-12-04T00:20:46Z"}"#
        let ep = try JSONDecoder().decode(ABSEpisode.self, from: Data(json.utf8))
        #expect(ep.publishedAt == "2025-12-04T00:20:46Z")
    }

    @Test func podcastItemWithEpisodesDecodes() throws {
        let json = """
        {"id":"item1","mediaType":"podcast","media":{"metadata":{"title":"Pod"},
         "episodes":[{"id":"e1","title":"Ep 1","publishedAt":1792346508607,"description":"d"}]}}
        """
        let item = try JSONDecoder().decode(ABSItem.self, from: Data(json.utf8))
        #expect(item.media?.episodes?.count == 1)
        #expect(item.media?.episodes?.first?.description == "d")
    }
}
