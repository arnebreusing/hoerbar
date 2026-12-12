import Testing
import Foundation
@testable import HoerbarKit

struct UserDecodeTests {
    // /api/me embeds all media progress; episode progress carries episodeId.
    @Test func mediaProgressWithEpisodeIdDecodes() throws {
        let json = #"{"id":"u1","username":"demo","type":"guest","mediaProgress":[{"id":"p1","libraryItemId":"li1","episodeId":"ep1","duration":755,"progress":0.1,"currentTime":12.5,"isFinished":false,"lastUpdate":1797062918281},{"id":"p2","libraryItemId":"li2","duration":3600,"progress":0.5,"currentTime":1800,"isFinished":false}]}"#
        let user = try JSONDecoder().decode(ABSUser.self, from: Data(json.utf8))
        #expect(user.mediaProgress?.count == 2)
        #expect(user.mediaProgress?.first?.episodeId == "ep1")
        #expect(user.mediaProgress?.last?.episodeId == nil)
    }

    @Test func mediaProgressMissingIsNil() throws {
        let json = #"{"id":"u1","username":"demo","type":"guest"}"#
        let user = try JSONDecoder().decode(ABSUser.self, from: Data(json.utf8))
        #expect(user.mediaProgress == nil)
    }
}
