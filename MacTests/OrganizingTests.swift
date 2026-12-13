import XCTest
@testable import BuccanetMac

/// The rules of organizing and finding that hold without a relay: which rooms each filter keeps,
/// when a search runs, where a search match falls in the text it was found in, and what a locked
/// room shows.
final class OrganizingTests: XCTestCase {
    private func room(_ id: String, peer: String? = nil, unread: UInt32 = 0, marked: Bool = false,
                      archived: Bool = false, lists: [String] = [], locked: Bool = false) -> RoomInfo {
        var room = RoomInfo.fixture(peer: peer, last: .fixture(1, text: "secret plans"))
        room.roomId = id
        room.unread = unread
        room.markedUnread = marked
        room.archived = archived
        room.lists = lists
        room.locked = locked
        return room
    }

    func testFiltersKeepTheirRoomsInOrderAndLeaveTheArchiveOut() {
        let rooms = [
            room("a", unread: 2), room("b", peer: "p"), room("c", marked: true, lists: ["work"]),
            room("d", unread: 5, archived: true), room("e", lists: ["work"]),
        ]
        XCTAssertEqual(RoomFilter.all.rooms(rooms).map(\.roomId), ["a", "b", "c", "e"])
        XCTAssertEqual(RoomFilter.unread.rooms(rooms).map(\.roomId), ["a", "c"], "a room marked unread counts as unread")
        XCTAssertEqual(RoomFilter.groups.rooms(rooms).map(\.roomId), ["a", "c", "e"], "a direct chat is no group")
        XCTAssertEqual(RoomFilter.list("work").rooms(rooms).map(\.roomId), ["c", "e"])
        XCTAssertEqual(RoomFilter.list("gone").valid(in: [ChatList(id: "work", name: "Work")]), .all)
        XCTAssertEqual(RoomFilter.list("work").valid(in: [ChatList(id: "work", name: "Work")]), .list("work"))
    }

    func testASearchRunsForWordsOrForAKindAlone() {
        XCTAssertFalse(SearchRequest(query: "  ", scope: nil).active, "an empty field shows the rooms")
        XCTAssertTrue(SearchRequest(query: "", scope: .links).active, "a kind alone lists everything of it")
        XCTAssertEqual(SearchRequest(query: " slides ", scope: .files).words, "slides")
    }

    func testMatchesFallOnTheCharactersTheCoreCountedInUTF16() throws {
        // "👋 Café crème": the wave takes two UTF-16 units, so "café" starts at 3.
        let text = "👋 Café crème"
        let span = try XCTUnwrap(SearchHighlight.span(TextRange(start: 3, end: 7), in: text))
        XCTAssertEqual(String(text[span]), "Café")
        XCTAssertNil(SearchHighlight.span(TextRange(start: 1, end: 3), in: text), "half of an emoji is no match")
        XCTAssertNil(SearchHighlight.span(TextRange(start: 10, end: 40), in: text), "a range past the end is skipped")
    }

    func testAnExcerptKeepsItsMatchAndItsOffsets() throws {
        let text = String(repeating: "word ", count: 20) + "needle\nafter"
        let start = UInt32(text.utf16.count - "needle\nafter".utf16.count)
        let cut = SearchHighlight.excerpt(text, ranges: [TextRange(start: start, end: start + 6)])
        XCTAssertTrue(cut.text.hasPrefix("…"))
        XCTAssertFalse(cut.text.contains("\n"), "the excerpt reads on one line")
        let span = try XCTUnwrap(SearchHighlight.span(try XCTUnwrap(cut.ranges.first), in: cut.text))
        XCTAssertEqual(String(cut.text[span]), "needle")
    }

    func testALockedRoomShowsNothingOfItsMessages() {
        XCTAssertEqual(RoomListPreview.of(room("a", locked: true)).text, "Locked")
        XCTAssertEqual(RoomListPreview.of(room("a")).text, "secret plans")
    }
}
