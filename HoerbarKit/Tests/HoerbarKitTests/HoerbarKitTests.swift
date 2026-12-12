import Testing
import Foundation
@testable import HoerbarKit

struct ABSErrorTests {
    @Test func invalidURLDescription() {
        let error = ABSError.invalidURL
        #expect(error.errorDescription == "Invalid server URL.")
    }

    @Test func httpErrorDescription() {
        let error = ABSError.httpError(statusCode: 404, message: "Not found")
        #expect(error.errorDescription == "Server error (HTTP 404): Not found")
    }

    @Test func authenticationFailedDescription() {
        let error = ABSError.authenticationFailed
        #expect(error.errorDescription == "Authentication failed. Check your credentials.")
    }
}

struct ModelTests {
    @Test func libraryCreation() {
        let library = Library(id: "lib-1", name: "Books", mediaType: .book)
        #expect(library.id == "lib-1")
        #expect(library.mediaType == .book)
    }

    @Test func bookCreation() {
        let book = Book(id: "book-1", title: "Test Book", author: "Author", narrator: nil, series: nil, duration: 3600, coverURL: nil)
        #expect(book.title == "Test Book")
        #expect(book.duration == 3600)
    }

    @Test func chapterCreation() {
        let chapter = Chapter(id: "ch-1", title: "Intro", start: 0, end: 120)
        #expect(chapter.end - chapter.start == 120)
    }
}
