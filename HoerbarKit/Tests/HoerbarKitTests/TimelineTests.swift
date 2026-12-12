import Testing
import Foundation
@testable import HoerbarKit

struct TimelineTests {
    // 3 tracks: 0-100, 100-250, 250-300
    private let timeline = Timeline(tracks: [
        .init(index: 1, startOffset: 0, duration: 100, contentURL: URL(string: "https://x/1.mp3")!),
        .init(index: 2, startOffset: 100, duration: 150, contentURL: URL(string: "https://x/2.mp3")!),
        .init(index: 3, startOffset: 250, duration: 50, contentURL: URL(string: "https://x/3.mp3")!)
    ])

    @Test func totalDuration() {
        #expect(timeline.totalDuration == 300)
    }

    @Test func locateStart() {
        #expect(timeline.locate(globalTime: 0) == (0, 0))
    }

    @Test func locateMiddleOfTrack() {
        #expect(timeline.locate(globalTime: 50) == (0, 50))
        #expect(timeline.locate(globalTime: 200) == (1, 100))
        #expect(timeline.locate(globalTime: 299) == (2, 49))
    }

    @Test func locateBoundaries() {
        #expect(timeline.locate(globalTime: 100) == (1, 0))
        #expect(timeline.locate(globalTime: 250) == (2, 0))
    }

    @Test func locateClamps() {
        #expect(timeline.locate(globalTime: -10) == (0, 0))
        #expect(timeline.locate(globalTime: 999) == (2, 50))
    }

    @Test func globalTimeRoundtrip() {
        for t in stride(from: 0.0, through: 300.0, by: 7.3) {
            let (track, local) = timeline.locate(globalTime: t)
            let back = timeline.globalTime(trackIndex: track, timeInTrack: local)
            #expect(abs(back - min(t, 300)) < 0.0001)
        }
    }

    @Test func globalTimeClamps() {
        #expect(timeline.globalTime(trackIndex: 1, timeInTrack: -5) == 100)
        #expect(timeline.globalTime(trackIndex: 1, timeInTrack: 9999) == 250)
        #expect(timeline.globalTime(trackIndex: 99, timeInTrack: 0) == 0)
    }

    @Test func emptyTimeline() {
        let empty = Timeline(tracks: [])
        #expect(empty.totalDuration == 0)
        #expect(empty.locate(globalTime: 10) == (0, 0))
        #expect(empty.globalTime(trackIndex: 0, timeInTrack: 5) == 0)
    }

    @Test func chapterLookup() {
        let chapters = [
            ABSChapter(id: "0", title: "Intro", start: 0, end: 100),
            ABSChapter(id: "1", title: "Middle", start: 100, end: 250),
            ABSChapter(id: "2", title: "End", start: 250, end: 300)
        ]
        #expect(timeline.chapter(at: 50, chapters: chapters)?.title == "Intro")
        #expect(timeline.chapter(at: 100, chapters: chapters)?.title == "Middle")
        #expect(timeline.chapter(at: 299, chapters: chapters)?.title == "End")
        #expect(timeline.chapter(at: 350, chapters: chapters)?.title == "End")
    }
}
