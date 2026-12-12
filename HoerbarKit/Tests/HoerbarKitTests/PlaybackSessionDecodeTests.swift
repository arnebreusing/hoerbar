import Testing
import Foundation
@testable import HoerbarKit

struct PlaybackSessionDecodeTests {
    // Play session carries the saved progress in currentTime — used for resume.
    @Test func sessionCurrentTimeDecodes() throws {
        let json = #"{"id":"s1","audioTracks":[{"index":1,"startOffset":0,"duration":10,"contentUrl":"/api/items/li/file/1"}],"currentTime":123.4,"duration":600.0}"#
        let s = try JSONDecoder().decode(ABSPlaybackSession.self, from: Data(json.utf8))
        #expect(s.currentTime == 123.4)
        #expect(s.duration == 600.0)
        #expect(s.audioTracks.count == 1)
    }

    @Test func mediaFullDescriptionDecodes() throws {
        let json = #"{"id":"li1","media":{"metadata":{"title":"T"},"description":"<p>Klappentext</p>","duration":100}}"#
        let item = try JSONDecoder().decode(ABSItem.self, from: Data(json.utf8))
        #expect(item.media?.description == "<p>Klappentext</p>")
    }
}
