import Foundation

/// Browsing state for libraries, home shelves, items and search.
@MainActor
@Observable
public final class LibraryManager {
    public private(set) var libraries: [ABSLibrary] = []
    public private(set) var homeShelves: [ABSShelf] = []
    public private(set) var items: [ABSItemMinified] = []
    public private(set) var searchResults: ABSSearchResults?
    public private(set) var series: [ABSSeries] = []
    public private(set) var authors: [ABSAuthor] = []
    public private(set) var isLoading = false
    public private(set) var error: String?

    public var selectedLibraryId: String?

    private let client: any ABSClient
    private var itemsPage = 0
    private var itemsTotal = 0
    private let pageSize = 30

    public init(client: any ABSClient) {
        self.client = client
    }

    public func loadLibraries() async {
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            libraries = try await client.getLibraries()
            if selectedLibraryId == nil {
                selectedLibraryId = libraries.first?.id
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    public func loadHome() async {
        guard let id = selectedLibraryId else { return }
        do {
            homeShelves = try await client.getPersonalizedShelves(libraryId: id)
        } catch {
            self.error = error.localizedDescription
        }
    }

    public func loadItems(reset: Bool = true) async {
        guard let id = selectedLibraryId else { return }
        if reset { itemsPage = 0; items = [] }
        isLoading = true
        defer { isLoading = false }
        do {
            let page = try await client.getLibraryItems(libraryId: id, limit: pageSize)
            itemsPage = page.page
            itemsTotal = page.total
            items.append(contentsOf: page.results)
        } catch {
            self.error = error.localizedDescription
        }
    }

    public var hasMoreItems: Bool { items.count < itemsTotal }

    public func search(_ query: String) async {
        guard let id = selectedLibraryId, !query.isEmpty else {
            searchResults = nil
            return
        }
        do {
            searchResults = try await client.searchLibrary(libraryId: id, query: query, limit: 20)
        } catch {
            self.error = error.localizedDescription
        }
    }

    public func loadSeries() async {
        guard let id = selectedLibraryId else { return }
        do {
            series = try await client.getSeries(libraryId: id, limit: 50).results
        } catch {
            self.error = error.localizedDescription
        }
    }

    public func loadAuthors() async {
        guard let id = selectedLibraryId else { return }
        do {
            authors = try await client.getAuthors(libraryId: id, limit: 50).results
        } catch {
            self.error = error.localizedDescription
        }
    }
}
