import XCTest
@testable import BuccanetMac

/// The rules of rooms that hold without a relay: what happened reads as a sentence, a poll is
/// ready only with a question and two different options, an event's time reads in the person's
/// zone, and the room's shared links come from its messages.
final class RoomsTests: XCTestCase {
    func testWhatHappenedReadsAsSentences() {
        XCTAssertEqual(SystemLine.sentence(.adminAdded(deviceId: "d", name: "Ada")), "Ada is now an admin")
        XCTAssertEqual(SystemLine.sentence(.adminsOnly(on: true)), "Only admins can send messages now")
        XCTAssertEqual(SystemLine.sentence(.disappearing(secs: 604_800)), "New messages disappear after 7 days")
        XCTAssertEqual(SystemLine.sentence(.disappearing(secs: 0)), "Messages no longer disappear")
        XCTAssertEqual(SystemLine.sentence(.titleChanged(title: "Harbor")), "The room is now called Harbor")
    }

    func testAPollNeedsAQuestionAndTwoDifferentOptions() {
        XCTAssertFalse(PollDraft.ready(question: " ", options: ["a", "b"]))
        XCTAssertFalse(PollDraft.ready(question: "Lunch?", options: ["Pizza", " "]))
        XCTAssertFalse(PollDraft.ready(question: "Lunch?", options: ["Pizza", "pizza"]))
        XCTAssertFalse(PollDraft.ready(question: "Lunch?", options: (1...13).map(String.init)))
        XCTAssertTrue(PollDraft.ready(question: "Lunch?", options: ["Pizza", "", "Sushi"]))
        XCTAssertEqual(PollDraft.cleaned(question: " Lunch? ", options: [" Pizza", "", "Sushi "]).1, ["Pizza", "Sushi"])
    }

    func testAnEventKeepsItsInstantAndReadsInThePersonsZone() throws {
        let start = try XCTUnwrap(EventTime.date("2026-12-12T17:00:00Z"))
        XCTAssertEqual(EventTime.text(start), "2026-12-12T17:00:00Z")
        let info = EventInfo(title: "Drinks", startsAt: "2026-12-12T17:00:00Z", endsAt: "2026-12-12T19:00:00Z", location: nil, description: nil, cancelled: false)
        let span = EventTime.span(info)
        XCTAssertTrue(span.contains(start.formatted(.dateTime.hour().minute())), span)
        XCTAssertFalse(span.contains("–"), "no dash between the times")
    }

    func testSharedLinksComeFromTheRoomsMessagesNewestFirst() {
        let older = ChatMessage.fixture(1, text: "see https://a.example/one.")
        let newer = ChatMessage.fixture(2, text: "and https://b.example and mail@c.example")
        let links = SharedContent.items(.links, in: [older, newer])
        XCTAssertEqual(links.map(\.title), ["https://b.example", "https://a.example/one"])
        XCTAssertEqual(links.first?.message.id, "m2")
    }

    @MainActor
    func testAGroupDraftCarriesEveryStepAndKeepsThePickOrder() {
        let form = GroupForm()
        form.toggle("ada")
        form.toggle("bob")
        form.toggle("ada")
        form.toggle("cy")
        form.title = "  Trip "
        form.about = " "
        form.adminsOnly = true
        form.disappearingSecs = 86_400
        let draft = form.draft
        XCTAssertEqual(draft.persons, ["bob", "cy"])
        XCTAssertEqual(draft.title, "Trip")
        XCTAssertNil(draft.description, "a blank description sends none")
        XCTAssertEqual(draft.settings.adminsOnly, true)
        XCTAssertEqual(draft.settings.disappearingSecs, 86_400)
        XCTAssertEqual(draft.policy.approval, true)
    }

    func testTheRoomListReadsAVoiceDraftAndWhatHappened() {
        let joined = ChatMessage.fixture(4, from: "", author: "", text: "", system: .memberJoined(deviceId: "x", name: "Xavier"))
        XCTAssertEqual(RoomPreview.of(.fixture(last: joined)).text, "Xavier joined")
        XCTAssertNil(RoomPreview.of(.fixture(last: joined)).lead)
        let voice = RoomPreview.of(.fixture(last: joined), voiceDraft: .seconds(11))
        XCTAssertEqual(voice.lead, "Draft:")
        XCTAssertEqual(voice.text, "Voice message 0:11")
        XCTAssertTrue(voice.draft)
        XCTAssertEqual(RoomPreview.of(.fixture(draft: "Hi"), voiceDraft: .seconds(11)).text, "Hi", "a written draft comes first")
        var gone = ChatMessage.fixture(5, text: "")
        gone.deleted = true
        XCTAssertEqual(RoomPreview.of(.fixture(last: gone)).text, "This message was deleted")
    }
}
