import Testing
import Foundation
@testable import HoerbarKit

struct LastPlayedStoreTests {
    @Test func saveLoadClearRoundtrip() async {
        let store = LastPlayedStore(defaults: UserDefaults(suiteName: "test-hoerbar-\(UUID().uuidString)")!)
        await store.clear()
        #expect(await store.load() == nil)
        let last = LastPlayed(itemId: "li_1", title: "Test Book", position: 123.4, savedAt: Date(timeIntervalSince1970: 1700000000))
        await store.save(last)
        let loaded = await store.load()
        #expect(loaded?.itemId == "li_1")
        #expect(loaded?.title == "Test Book")
        #expect(loaded?.position == 123.4)
        #expect(loaded?.savedAt == Date(timeIntervalSince1970: 1700000000))
        await store.clear()
        #expect(await store.load() == nil)
    }
}
