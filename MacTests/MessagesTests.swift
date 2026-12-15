import XCTest
@testable import BuccanetMac

/// The rules of a conversation and of the room list that hold without a relay: the outbox swapped
/// in place, ticks that only move up, runs and the unread separator, previews and drafts, links,
/// and the room list's times.
final class MessagesTests: XCTestCase {
    private func message(_ seq: UInt64, id: String? = nil, own: Bool = false, from device: String = "eve-phone",
                         delivery: Delivery? = nil, text: String = "hi", at: String = "2026-12-06T10:00:00.000Z") -> ChatMessage {
        .fixture(
            seq, id: id, from: own ? "my-mac" : device, author: own ? "Ilan" : "Eve Adams", text: text, at: at, own: own,
            delivery: delivery ?? (own ? .sent : nil)
        )
    }

    private func room(peer: String? = nil, last: ChatMessage? = nil, draft: String? = nil) -> RoomInfo {
        .fixture(peer: peer, last: last, draft: draft)
    }

    func testAQueuedTextIsSwappedInPlaceOnceSent() {
        var entries = TimelineEntries()
        entries.prepend([message(1), message(2)])
        entries.apply(outgoing: message(0, id: "out", own: true, delivery: .pending))
        entries.apply(outgoing: message(0, id: "out2", own: true, delivery: .pending))
        XCTAssertEqual(entries.all.map(\.id), ["m1", "m2", "out", "out2"])
        entries.apply(outgoing: message(3, id: "out", own: true, delivery: .sent))
        XCTAssertEqual(entries.all.map(\.id), ["m1", "m2", "out", "out2"], "the sent text keeps its place before the one still waiting")
        XCTAssertEqual(entries.all.map(\.seq), [1, 2, 3, 0])
        entries.apply(outgoing: message(0, id: "out2", own: true, delivery: .failed))
        XCTAssertEqual(entries.outbox.first?.delivery, .failed)
        entries.discard("out2")
        XCTAssertEqual(entries.all.map(\.id), ["m1", "m2", "out"])
    }

    func testATextTheRelayTookBeforeTheQueueReturnedShowsOnce() {
        var entries = TimelineEntries()
        entries.apply(outgoing: message(4, id: "fast", own: true, delivery: .sent))
        entries.apply(outgoing: message(0, id: "fast", own: true, delivery: .pending))
        XCTAssertEqual(entries.all.map(\.id), ["fast"])
        XCTAssertEqual(entries.all.first?.delivery, .sent)
    }

    func testAReceivedMessageTakesItsPlaceOnce() {
        var entries = TimelineEntries()
        entries.prepend([message(1), message(3)])
        XCTAssertTrue(entries.insert(message(2)))
        XCTAssertFalse(entries.insert(message(2)), "a message the network repeats shows once")
        XCTAssertEqual(entries.all.map(\.seq), [1, 2, 3])
        var told = message(2)
        told.text = "edited"
        XCTAssertFalse(entries.insert(told), "a message told again keeps its row")
        XCTAssertEqual(entries.all.map(\.text), ["hi", "edited", "hi"], "the newest telling of an id takes its row")
    }

    func testNotesOfOneCommitShareASeqAndEachShows() {
        var entries = TimelineEntries()
        entries.prepend([message(1)])
        var joined = ChatMessage.fixture(2, id: "sys-2-0", text: "")
        joined.system = .adminAdded(deviceId: "d", name: "Ada")
        var admin = ChatMessage.fixture(2, id: "sys-2-1", text: "")
        admin.system = .adminsOnly(on: true)
        XCTAssertTrue(entries.insert(joined))
        XCTAssertTrue(entries.insert(admin), "a second note at the same seq is its own row")
        XCTAssertEqual(entries.all.map(\.id), ["m1", "sys-2-0", "sys-2-1"])
    }

    func testTicksOnlyMoveUp() {
        var entries = TimelineEntries()
        entries.prepend([message(1, own: true), message(2, own: true), message(3, own: true), message(4)])
        entries.apply(deliveredSeq: 2, readSeq: 1)
        XCTAssertEqual(entries.all.map(\.delivery), [.read, .delivered, .sent, nil])
        entries.apply(deliveredSeq: 1, readSeq: 0)
        XCTAssertEqual(entries.all.map(\.delivery), [.read, .delivered, .sent, nil], "a late delivery takes no tick back")
    }

    func testRunsBreakAtTheUnreadSeparator() {
        let rows = ConversationModel.rows([message(1), message(2), message(3), message(4, own: true)], unreadFrom: "m3")
        XCTAssertEqual(rows.map(\.firstInRun), [true, false, true, true])
        XCTAssertEqual(rows.map(\.unreadStart), [false, false, true, false])
        XCTAssertEqual(rows.compactMap(\.day).count, 1, "one day separator for one day")
    }

    func testPreviewNamesTheAuthorAndShowsTheDraft() {
        XCTAssertEqual(RoomListPreview.of(room(last: message(1))).lead, "Eve:")
        XCTAssertNil(RoomListPreview.of(room(peer: "eve", last: message(1))).lead, "a direct chat needs no name")
        XCTAssertEqual(RoomListPreview.of(room(last: message(1, own: true))).lead, "You:")
        let drafted = RoomListPreview.of(room(last: message(1), draft: "line one\nline two"))
        XCTAssertEqual(drafted, RoomListPreview(lead: "Draft:", text: "line one", draft: true), "the first line only")
        XCTAssertFalse(RoomListPreview.of(room(last: message(1), draft: "  \n")).draft, "a blank draft is no draft")
    }

    func testLinksLeaveSentencePunctuationOut() {
        let text = "See https://buccanet.com/docs. Mail ada@example.com, or (https://en.wikipedia.org/wiki/Ada_(language))!"
        let links = MessageLinks.links(in: text).map { String(text[$0.0]) }
        XCTAssertEqual(links, ["https://buccanet.com/docs", "ada@example.com", "https://en.wikipedia.org/wiki/Ada_(language)"])
        XCTAssertEqual(MessageLinks.links(in: text)[1].1.scheme, "mailto")
    }

    func testListTimesFollowTheDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let now = try XCTUnwrap(MessageTime.date("2026-12-11T09:00:00Z"))
        let lateYesterday = try XCTUnwrap(MessageTime.date("2026-12-10T23:30:00Z"))
        XCTAssertEqual(MessageTime.listTime(lateYesterday, twentyFour: true, now: now, calendar: calendar), "Yesterday")
        let afterMidnight = try XCTUnwrap(MessageTime.date("2026-12-12T00:05:00Z"))
        XCTAssertNotEqual(MessageTime.listTime(lateYesterday, twentyFour: true, now: afterMidnight, calendar: calendar), "Yesterday")
    }

    func testAChangedMessageKeepsItsPlaceAndRemovedOnesLeave() {
        var entries = TimelineEntries()
        entries.prepend([message(1), message(2), message(3)])
        entries.update(message(2, text: "edited"))
        XCTAssertEqual(entries.all.map(\.text), ["hi", "edited", "hi"])
        entries.update(message(9, text: "elsewhere"))
        XCTAssertEqual(entries.all.count, 3, "a change to a message outside the pages held adds nothing")
        entries.remove(["m1", "m3"])
        XCTAssertEqual(entries.all.map(\.id), ["m2"])
    }

    func testWhatHappenedToTheRoomBreaksARun() {
        let joined = ChatMessage.fixture(2, from: "", author: "", text: "", system: .memberJoined(deviceId: "x", name: "Xavier"))
        let rows = ConversationModel.rows([message(1), joined, message(3)])
        XCTAssertEqual(rows.map(\.firstInRun), [true, true, true])
        XCTAssertEqual(SystemLine.sentence(.memberJoined(deviceId: "x", name: "Xavier")), "Xavier joined")
        XCTAssertEqual(SystemLine.sentence(.memberJoined(deviceId: "x", name: "Xavier"), me: "x"), "You joined", "this device's own joining reads You joined")
        XCTAssertEqual(SystemLine.sentence(.memberJoined(deviceId: "x", name: "Xavier"), me: "y"), "Xavier joined")
    }

    func testOneToThreeEmojiAloneShowLargerWithoutABubble() {
        var party = ChatMessage.fixture(1, text: "🎉🎉")
        party.largeEmoji = 2
        XCTAssertTrue(party.largeEmojiAlone)
        party.replyTo = Quote(id: "m0", authorName: "Eve", excerpt: "hi", available: true, deleted: false, own: false, origin: nil)
        XCTAssertFalse(party.largeEmojiAlone, "a reply keeps its bubble")
        XCTAssertEqual(BubbleWidth.most(in: 500), 400, "a bubble grows to 80 percent of the conversation")
        XCTAssertNotEqual(Palette.everydayLight.authorInk("alice-phone"), Palette.everydayLight.authorInk("bob-laptop"))
    }

    func testVoiceOverReadsAuthorTimeTextAndReactions() {
        var message = ChatMessage.fixture(1, author: "Eve Adams", text: "Lunch at noon")
        message.reactions = [ReactionCount(emoji: "👍", count: 2, mine: false)]
        let spoken = MessageSpeech.label(message)
        XCTAssertTrue(spoken.hasPrefix("Eve Adams, "), spoken)
        XCTAssertTrue(spoken.contains("Lunch at noon") && spoken.contains("👍 2"), spoken)
        XCTAssertEqual(MessageSpeech.aboutAuthor(message), "About Eve Adams", "someone else's card opens from the message")
        message.replyTo = Quote(id: "m0", authorName: "Ilan", excerpt: "Lunch?", available: true, deleted: false, own: true, origin: nil)
        XCTAssertTrue(MessageSpeech.label(message).contains("Replying to You"), "a reply says whom it answers")
        message.own = true
        XCTAssertNil(MessageSpeech.aboutAuthor(message))
    }

    @MainActor
    func testMeasuringTheMacComposerKeepsTheWidthItDrawsWith() throws {
        let scroll = NSTextView.scrollableTextView()
        let view = try XCTUnwrap(scroll.documentView as? NSTextView)
        view.frame = NSRect(x: 0, y: 0, width: 880, height: 16)
        view.string = "Hello there 👍"
        let drawn = try XCTUnwrap(view.textContainer).containerSize
        let font = NSFont.systemFont(ofSize: 13)
        _ = MacComposerField.height(of: view, width: 0, font: font, maxLines: 6)
        XCTAssertEqual(view.textContainer?.containerSize.width, drawn.width, "a measure at width 0 left the text no room to draw")
        XCTAssertLessThan(MacComposerField.height(of: view, width: 880, font: font, maxLines: 6), 40, "one line stays one line")
    }

    @MainActor
    func testAnEmojiAloneFromTheRecentRowLaysOutInTheFieldsWidth() throws {
        let scroll = NSTextView.scrollableTextView()
        let view = try XCTUnwrap(scroll.documentView as? NSTextView)
        view.frame = NSRect(x: 0, y: 0, width: 880, height: 16)
        let container = try XCTUnwrap(view.textContainer)
        container.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        // What a pick from Recent adds is the glyph the row shows.
        var uses = RecentEmoji.adding("👍🏽", to: [:])
        uses = RecentEmoji.adding("❤️", to: uses)
        let glyph = try XCTUnwrap(RecentEmoji.ranked(uses).first)
        view.string = glyph
        _ = MacComposerField.height(of: view, width: 0, font: NSFont.systemFont(ofSize: 13), maxLines: 6)
        XCTAssertEqual(container.containerSize.width, 880, "an emoji alone lays out in the field's width")
        XCTAssertEqual(view.string, glyph, "the field holds the very glyph the row shows")
    }

    func testAMessageRisesInUnlessMotionIsReducedAndTheListHoldsItsFootBeforeIOS18() {
        XCTAssertNil(MessageInsertion.animation(reduced: true), "reduced motion shows a message at once")
        XCTAssertNotNil(MessageInsertion.animation(reduced: false))
        XCTAssertTrue(ReadingPoint.holdsByHand(anchorsItself: false, bottom: true), "iOS 17 and macOS 14 go back to the newest line")
        XCTAssertFalse(ReadingPoint.holdsByHand(anchorsItself: false, bottom: false), "reading history stays where it is")
        XCTAssertFalse(ReadingPoint.holdsByHand(anchorsItself: true, bottom: true), "iOS 18 and macOS 15 anchor by themselves")
    }

    @MainActor
    func testAReplyComesBackWithItsDraftAndSaysWhenItsMessageIsGone() {
        var room = RoomInfo.fixture(draft: "See you there")
        room.draftReply = Quote(id: "m7", authorName: "Eve Adams", excerpt: "Lunch at noon", available: true, deleted: false, own: false, origin: nil)
        let controller = ConversationController(room: room)
        XCTAssertEqual(controller.draft, "See you there")
        XCTAssertEqual(controller.replyTo?.id, "m7", "the reply bar did not come back with the draft")
        XCTAssertEqual(QuoteText.card(Quote(id: "m7", authorName: "Eve", excerpt: "Lunch", available: true, deleted: true, own: false, origin: nil)), "This message was deleted")
        XCTAssertEqual(QuoteText.card(Quote(id: "m7", authorName: "Eve", excerpt: "Lunch", available: false, deleted: false, own: false, origin: nil)), "This message is no longer on this device")
        XCTAssertEqual(QuoteText.quote(of: .fixture(7, text: "Lunch at noon")).excerpt, "Lunch at noon")
        XCTAssertEqual(QuoteText.author(QuoteText.quote(of: .fixture(8, text: "Mine", own: true))), "You", "a reply to one's own message reads You")
        XCTAssertFalse(ReplyBar.sendAnswered(old: nil, new: 0), "the room's messages loading keeps a restored reply")
        XCTAssertTrue(ReplyBar.sendAnswered(old: 0, new: 1), "a send answers the quote")
    }

    func testAPrivateReplyNamesTheRoomItsMessageCameFrom() {
        let origin = QuoteOrigin(roomId: "r1", roomTitle: "Board")
        let quote = Quote(id: "m7", authorName: "Eve", excerpt: "Agenda", available: true, deleted: false, own: false, origin: origin)
        XCTAssertEqual(QuoteText.heading(quote), "Replying to Eve · Board")
        XCTAssertEqual(QuoteText.heading(Quote(id: "m7", authorName: "Eve", excerpt: "Agenda", available: true, deleted: false, own: false, origin: nil)), "Replying to Eve")
    }

    @MainActor
    func testCopyingAMessageSaysCopied() {
        let session = Session()
        let controller = ConversationController(room: .fixture())
        controller.session = session
        controller.copy([.fixture(1, text: "Hello Sam")])
        XCTAssertEqual(session.notice, "Copied")
    }

    func testTheComposerStopsAtTheCoresTextLimit() {
        XCTAssertGreaterThan(TextLimit.max, 0, "the limit comes from the core")
        XCTAssertEqual(TextLimit.cap("abcdef", max: 6).text, "abcdef")
        XCTAssertEqual(TextLimit.cap("abcdefg", max: 6).text, "abcdef")
        XCTAssertFalse(TextLimit.cap("abcdefg", max: 6).cut, "one key typed at the limit just stops")
        XCTAssertTrue(TextLimit.cap("abcdefgh", max: 6).cut, "a paste past the limit is cut with a note")
        XCTAssertEqual(TextLimit.cap("abcde👍", max: 6).text, "abcde👍")
        XCTAssertEqual(TextLimit.cap("abcd👨‍👩‍👧", max: 6).text, "abcd", "a character is kept whole or not at all")
        XCTAssertNil(TextLimit.counter(String(repeating: "a", count: 15_000), max: 16_000))
        // The numbers read as the person's locale writes them: "15,620" in English, "15 620" in French.
        XCTAssertEqual(TextLimit.counter(String(repeating: "a", count: 15_620), max: 16_000), "\(15_620.formatted()) / \(16_000.formatted())")
    }

    func testOnlyALongTextIsMeasuredForTheFold() {
        XCTAssertFalse(TextFold.mayFold("A short message"))
        XCTAssertTrue(TextFold.mayFold(String(repeating: "x", count: 16_000)), "a word of 16,000 characters")
        XCTAssertTrue(TextFold.mayFold(String(repeating: "line\n", count: 30)), "30 short lines")
        XCTAssertTrue(MessageSpeech.keepsParts(.fixture(1, text: String(repeating: "x", count: 16_000))), "Read more stays reachable")
    }

    func testASwipeFollowsTheFingerAndAnswersOnlyPastTheThreshold() {
        XCTAssertEqual(SwipeBack.offset(dx: 30, dy: 2, current: 0), 30)
        XCTAssertEqual(SwipeBack.offset(dx: 10, dy: 40, current: 0), 0, "a mostly vertical move stays a scroll")
        XCTAssertEqual(SwipeBack.offset(dx: 96, dy: 0, current: 0), 66, "a quarter of the travel past the threshold")
        XCTAssertEqual(SwipeBack.offset(dx: -20, dy: 0, current: 30), 0, "coming back past the start rests at zero")
        XCTAssertTrue(SwipeBack.answers(dx: 70, dy: 10))
        XCTAssertFalse(SwipeBack.answers(dx: 40, dy: 0), "short of the threshold")
        XCTAssertFalse(SwipeBack.answers(dx: 70, dy: 90), "mostly vertical")
    }
}
