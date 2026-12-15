import XCTest
@testable import BuccanetMac

/// The rules of rooms that hold without a relay: what happened reads as a sentence, a poll is
/// ready only with a question and two different options and closes at its deadline, an event's time reads in the person's
/// zone, and the room's shared links come from its messages.
final class RoomsTests: XCTestCase {
    func testWhatHappenedReadsAsSentences() {
        XCTAssertEqual(SystemLine.sentence(.adminAdded(deviceId: "d", name: "Ada")), "Ada is now an admin")
        XCTAssertEqual(SystemLine.sentence(.adminsOnly(on: true)), "Only admins can send messages now")
        XCTAssertEqual(SystemLine.sentence(.disappearing(secs: 604_800)), "New messages disappear after 7 days")
        XCTAssertEqual(SystemLine.sentence(.disappearing(secs: 0)), "Messages no longer disappear")
        XCTAssertEqual(SystemLine.sentence(.titleChanged(title: "Harbor")), "The room is now called Harbor")
        XCTAssertEqual(SystemLine.sentence(.approval(on: false)), "New members now join without waiting for an admin")
        XCTAssertEqual(SystemLine.sentence(.memberLimit(max: 50)), "The room now takes up to 50 members")
        XCTAssertEqual(SystemLine.sentence(.agentBurst(burst: .max)), "Agents can now send messages in a row without a limit")
    }

    func testAPollNeedsAQuestionAndTwoDifferentOptions() {
        XCTAssertFalse(PollDraft.ready(question: " ", options: ["a", "b"]))
        XCTAssertFalse(PollDraft.ready(question: "Lunch?", options: ["Pizza", " "]))
        XCTAssertFalse(PollDraft.ready(question: "Lunch?", options: ["Pizza", "pizza"]))
        XCTAssertFalse(PollDraft.ready(question: "Lunch?", options: (1...13).map(String.init)))
        XCTAssertTrue(PollDraft.ready(question: "Lunch?", options: ["Pizza", "", "Sushi"]))
        XCTAssertEqual(PollDraft.cleaned(question: " Lunch? ", options: [" Pizza", "", "Sushi "]).1, ["Pizza", "Sushi"])
    }

    func testAPollWithADeadlineSaysWhenItClosesAndClosesThen() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let closesAtMs = UInt64((now.timeIntervalSince1970 + 2 * 3600) * 1000)
        let poll = PollView(question: "Lunch?", options: [], multiple: false, closed: false, voters: 0, closesAtMs: closesAtMs)
        let open = PollTiming(poll: poll, now: now)
        XCTAssertFalse(open.closed)
        XCTAssertTrue(open.subtitle.hasPrefix("Choose one · Closes in 2 hours"), open.subtitle)
        XCTAssertTrue(PollTiming(poll: poll, now: now.addingTimeInterval(2 * 3600)).closed, "the poll closes at its deadline")
        let ticks = Array(PollClock(deadline: open.deadline).entries(from: now, mode: .normal))
        XCTAssertEqual(ticks.last, open.deadline, "the card redraws at the deadline")
        XCTAssertEqual(ticks.count, 121)
        XCTAssertEqual(Array(PollClock(deadline: nil).entries(from: now, mode: .normal)), [now])
        XCTAssertFalse(PollDraft.deadlines(from: now).contains(now), "a deadline lies ahead")
        let earliest = PollDraft.deadlines(from: now).lowerBound
        XCTAssertTrue(PollDraft.holds(earliest, now: now.addingTimeInterval(20)), "the earliest deadline still holds while the poll is finished")
        XCTAssertFalse(PollDraft.holds(earliest, now: now.addingTimeInterval(61)), "a deadline that passed no longer holds")
        XCTAssertEqual(PollDraft.clamped(now.addingTimeInterval(-36_000), now: now), earliest, "a time stepped into the past becomes the earliest deadline")
    }

    func testARoomWithoutItsOwnLevelShowsTheDefaultItFollows() {
        XCTAssertEqual(RoomNotificationWording.defaultRow(.mentions, chosen: false), "Default (Mentions and replies only)")
        XCTAssertEqual(RoomNotificationWording.defaultRow(.every, chosen: true), "Use default (Every message)")
        XCTAssertEqual(ForwardWording.waiting(2), "This device needs the attachments of 2 messages before forwarding them. Open them first, then forward.")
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
        XCTAssertEqual(RoomListPreview.of(.fixture(last: joined)).text, "Xavier joined")
        XCTAssertNil(RoomListPreview.of(.fixture(last: joined)).lead)
        let voice = RoomListPreview.of(.fixture(last: joined), voiceDraft: .seconds(11))
        XCTAssertEqual(voice.lead, "Draft:")
        XCTAssertEqual(voice.text, "Voice message 0:11")
        XCTAssertTrue(voice.draft)
        XCTAssertEqual(RoomListPreview.of(.fixture(draft: "Hi"), voiceDraft: .seconds(11)).text, "Hi", "a written draft comes first")
        var gone = ChatMessage.fixture(5, text: "")
        gone.deleted = true
        XCTAssertEqual(RoomListPreview.of(.fixture(last: gone)).text, "This message was deleted")
    }

    func testEveryStateHasOneColourSymbolAndSpokenWord() {
        let palette = Palette.everydayLight
        XCTAssertEqual(ControlState.chosen(true), .selected)
        XCTAssertEqual(ControlState.selected.symbol, "checkmark.circle.fill")
        XCTAssertEqual(ControlState.error.ink(palette), palette.error)
        XCTAssertEqual(ControlState.success.ink(palette), palette.tint)
        XCTAssertEqual(ControlState.disabled.ink(palette), palette.muted)
        XCTAssertNil(ControlState.normal.spoken)
        XCTAssertEqual(ControlState.busy.spoken, "In progress")
    }

    func testPhotosStayOnDiskUnderTheirLimitAndOnlyByHexIds() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("photo-cache-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let cache = PhotoDiskCache(folder: folder, limit: 250)
        cache.write(Data(repeating: 1, count: 100), as: "aa01")
        Thread.sleep(forTimeInterval: 0.05)
        cache.write(Data(repeating: 2, count: 100), as: "bb02")
        Thread.sleep(forTimeInterval: 0.05)
        cache.write(Data(repeating: 3, count: 100), as: "cc03")
        XCTAssertNil(cache.read("aa01"), "the photo read longest ago goes past the limit")
        XCTAssertEqual(cache.read("cc03")?.count, 100)
        cache.write(Data([1]), as: "../escape")
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.deletingLastPathComponent().appendingPathComponent("escape").path))
    }

    func testTheDefaultRowShowsTheLevelTheCoreApplies() {
        var room = RoomInfo.fixture(peer: "bob")
        room.notifications = .mentions
        room.notificationsChosen = false
        let defaults = NotificationDefaults(direct: .every, groups: .every, reactions: true)
        XCTAssertEqual(RoomNotificationWording.followed(room, defaults: defaults), .mentions, "a room without its own level shows what the core applies")
        room.notificationsChosen = true
        room.notifications = .off
        XCTAssertEqual(RoomNotificationWording.followed(room, defaults: defaults), .every, "a chosen level reads its category's default for Use default")
    }

    func testTextsARoomTookWithItAreCounted() {
        let lost = LostTexts(room: "Board", texts: ["See you", "Bring the slides"])
        XCTAssertEqual(lost.sentence, "You're no longer in Board. 2 messages weren't sent.")
        XCTAssertEqual(LostTexts(room: "Board", texts: ["See you"]).sentence, "You're no longer in Board. 1 message wasn't sent.")
        XCTAssertEqual(lost.copied, "See you\n\nBring the slides")
    }

    func testADirectChatKeepsTheNameOfAPersonWhoLeft() {
        var room = RoomInfo.fixture(peer: "p-bob")
        room.title = nil
        room.peerName = "Bob Martin"
        room.peerLeft = true
        XCTAssertEqual(room.name, "Bob Martin")
        XCTAssertEqual(ChatWording.leave(room), "Delete chat")
        XCTAssertEqual(ChatWording.leave(.fixture()), "Leave room")
    }

    func testOptionArrowsStepThroughTheRoomsInTheListsOrder() {
        var first = RoomInfo.fixture()
        first.roomId = "a"
        var second = RoomInfo.fixture()
        second.roomId = "b"
        let rooms = [first, second]
        XCTAssertEqual(RoomStepping.room(from: "a", by: 1, in: rooms), "b")
        XCTAssertEqual(RoomStepping.room(from: "b", by: -1, in: rooms), "a")
        XCTAssertNil(RoomStepping.room(from: "b", by: 1, in: rooms), "past the last room")
        XCTAssertEqual(RoomStepping.room(from: nil, by: 1, in: rooms), "a")
        XCTAssertEqual(RoomStepping.room(from: nil, by: -1, in: rooms), "b")
        XCTAssertNil(RoomStepping.room(from: nil, by: 1, in: []))
    }

    func testARoomWithoutMessagesSaysHowManyItHoldsAndADirectChatThatNothingWasWritten() {
        let member = MemberInfo.fixture("d-eve", name: "Eve Adams", personId: "p-eve")
        XCTAssertEqual(RoomListPreview.of(.fixture(members: [member])).text, "1 member")
        XCTAssertEqual(RoomListPreview.of(.fixture(members: [member, member])).text, "2 members")
        XCTAssertEqual(RoomListPreview.of(.fixture(members: [member, member], peer: "p-eve")).text, "No messages yet")
    }

    func testAnInvitationToAChatThatIsGoneSaysSo() {
        XCTAssertTrue(InvitationWording.gone(BuccanetError.Failed(reason: "gone", code: "invite_expired")))
        XCTAssertTrue(InvitationWording.gone(BuccanetError.Failed(reason: "gone", code: "not_found")))
        XCTAssertFalse(InvitationWording.gone(BuccanetError.Failed(reason: "slow", code: "network")))
    }

    func testLeavingARoomWhereThePersonIsAloneSaysItDeletesTheRoom() {
        let me = MemberInfo.fixture("d-me", name: "Sam", personId: "p-sam")
        let eve = MemberInfo.fixture("d-eve", name: "Eve", personId: "p-eve")
        XCTAssertEqual(ChatWording.leaveExplained(.fixture(members: [me])), "You're the only member. Leaving deletes this room.")
        XCTAssertNotEqual(ChatWording.leaveExplained(.fixture(members: [me, eve])), "You're the only member. Leaving deletes this room.")
    }

    func testAPreviewKeepsTheFirstLineCutAtAHundredCharacters() {
        XCTAssertEqual(RoomListPreview.oneLine("Lunch?\nAt noon"), "Lunch?")
        XCTAssertEqual(RoomListPreview.oneLine("\n\nHello"), "Hello")
        let long = RoomListPreview.oneLine(String(repeating: "x", count: 16_000))
        XCTAssertEqual(long.count, 101)
        XCTAssertTrue(long.hasSuffix("…"))
        let family = RoomListPreview.oneLine(String(repeating: "a", count: 99) + "👨‍👩‍👧" + "tail")
        XCTAssertTrue(family.hasPrefix(String(repeating: "a", count: 99) + "👨‍👩‍👧"), "a character is kept whole")
    }
}
