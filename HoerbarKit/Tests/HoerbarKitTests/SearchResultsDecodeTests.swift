import Testing
import Foundation
@testable import HoerbarKit

struct SearchResultsDecodeTests {
    // Real shape from ABS 2.38.0 (server source libraryItemsBookFilters.search):
    // book/podcast entries are { "libraryItem": {...} }, series are { "series": {...}, "books": [...] },
    // and media is the flat media object (title/authorName), not under "metadata".
    @Test func decodesWrappedSearchResults() throws {
        let json = """
        {"book":[{"libraryItem":{"id":"li-1","mediaType":"book","media":{"title":"Aesop's Fables","authorName":"Aesop"}}}],
         "podcast":[{"libraryItem":{"id":"li-9","mediaType":"podcast","media":{"title":"Pod"}}}],
         "series":[{"series":{"id":"s1","name":"Fables"},"books":[]}],
         "authors":[{"id":"a1","name":"Aesop"}],
         "narrators":[],"tags":[],"genres":[]}
        """
        let r = try JSONDecoder().decode(ABSSearchResults.self, from: Data(json.utf8))
        #expect(r.book.count == 1)
        #expect(r.book[0].id == "li-1")
        #expect(r.book[0].media?.metadata?.title == "Aesop's Fables")
        #expect(r.book[0].media?.metadata?.authorName == "Aesop")
        #expect(r.podcast.first?.id == "li-9")
        #expect(r.podcast.first?.media?.metadata?.title == "Pod")
        #expect(r.series.first?.name == "Fables")
        #expect(r.author.first?.name == "Aesop")
    }
}
