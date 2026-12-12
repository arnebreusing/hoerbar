import SwiftUI
import HoerbarKit

struct SeriesListView: View {
    @Bindable var manager: LibraryManager

    var body: some View {
        List(manager.series) { series in
            Text(series.name)
        }
        .navigationTitle("Series")
        .task { await manager.loadSeries() }
    }
}

struct AuthorsListView: View {
    @Bindable var manager: LibraryManager

    var body: some View {
        List(manager.authors) { author in
            Text(author.name)
        }
        .navigationTitle("Authors")
        .task { await manager.loadAuthors() }
    }
}
