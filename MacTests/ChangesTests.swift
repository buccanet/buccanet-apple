import XCTest
@testable import BuccanetMac

/// The rules of acting on messages that hold without a relay: the text styles read the same way on
/// every platform, mentions and the `@` picker, what Copy puts on the clipboard, and where a
/// message's actions open.
final class ChangesTests: XCTestCase {
    func testMarkersStyleWholeWordsAndDropTheMarkers() {
        let styled = MessageFormatting.attributed("say *hi* to _you_ ~now~ `a*b*c`")
        XCTAssertEqual(String(styled.characters), "say hi to you now a*b*c")
        let intents = styled.runs.compactMap { run in run.inlinePresentationIntent.map { (String(styled[run.range].characters), $0) } }
        XCTAssertEqual(intents.map(\.0), ["hi", "you", "now", "a*b*c"])
        XCTAssertEqual(intents.map(\.1), [.stronglyEmphasized, .emphasized, .strikethrough, .code])
    }

    func testMarkersUsedLiterallyStayAsWritten() {
        for text in ["snake_case_name", "2*3*4", "a * b * c", "*", "**", "price: 5*", "_ spaced _"] {
            XCTAssertEqual(String(MessageFormatting.attributed(text).characters), text, text)
        }
    }

    func testStylesNestAndStopAtTheLineEnd() {
        let styled = MessageFormatting.attributed("*bold _both_*\n*not\nclosed*")
        XCTAssertEqual(String(styled.characters), "bold both\n*not\nclosed*")
        let both = styled.runs.first { String(styled[$0.range].characters) == "both" }
        XCTAssertEqual(both?.inlinePresentationIntent, [.stronglyEmphasized, .emphasized])
    }

    func testAMentionLinksToItsMemberAndLinksStayLinks() throws {
        let styled = MessageFormatting.attributed(
            "@eve adams see https://buccanet.com.", mentions: [.init(name: "Eve Adams", deviceId: "eve-phone")]
        )
        let mention = try XCTUnwrap(styled.runs.first { $0.link?.scheme == MessageFormatting.memberScheme })
        XCTAssertEqual(String(styled[mention.range].characters), "@eve adams")
        XCTAssertEqual(mention.link.flatMap(MessageFormatting.member(in:)), "eve-phone")
        let link = try XCTUnwrap(styled.runs.first { $0.link?.scheme == "https" })
        XCTAssertEqual(String(styled[link.range].characters), "https://buccanet.com", "the full stop stays out of the link")
    }

    func testThePickerFollowsTheNameTypedAfterAnAt() {
        XCTAssertEqual(MentionQuery.typed(in: "hello @ev"), "ev")
        XCTAssertEqual(MentionQuery.typed(in: "@"), "")
        XCTAssertNil(MentionQuery.typed(in: "mail@example"), "an address is no mention")
        XCTAssertNil(MentionQuery.typed(in: "hello @eve\nnext"))
        XCTAssertEqual(MentionQuery.complete("hello @ev", with: "Eve Adams"), "hello @Eve Adams ")
    }

    func testCopyingSeveralMessagesPutsThemOldestFirstWithoutIds() {
        let first = ChatMessage.fixture(3, text: "line one\nwith a break", at: "2026-12-06T10:00:00.000Z")
        let second = ChatMessage.fixture(5, author: "Bob", text: "été ✓", at: "2026-12-06T10:01:00.000Z")
        XCTAssertEqual(MessageCopy.text(of: [first]), "line one\nwith a break")
        func stamp(_ at: String) -> String { MessageTime.date(at)!.formatted(date: .abbreviated, time: .shortened) }
        let copied = MessageCopy.text(of: [second, first])
        XCTAssertEqual(copied, "[\(stamp(first.at))] Eve Adams: line one\nwith a break\n[\(stamp(second.at))] Bob: été ✓")
        XCTAssertFalse(copied.contains("m3"), "no message id on the clipboard")
    }

    func testTheReactionBarStaysOnScreen() {
        let area = CGSize(width: 400, height: 800)
        let bar = CGSize(width: 350, height: 52)
        let menu = CGSize(width: 240, height: 300)
        let nearTop = Placement(bubble: CGRect(x: 20, y: 10, width: 200, height: 40), area: area, bar: bar, menu: menu, margin: 8)
        XCTAssertGreaterThan(nearTop.barCenter.y, 50, "a bubble at the top puts the bar under it")
        let low = Placement(bubble: CGRect(x: 180, y: 700, width: 200, height: 40), area: area, bar: bar, menu: menu, margin: 8)
        XCTAssertLessThan(low.barCenter.y, 700, "the bar sits above a bubble near the bottom")
        XCTAssertLessThanOrEqual(low.menuCenter.y + menu.height / 2, 792, "the actions stay above the bottom edge")
        XCTAssertLessThanOrEqual(low.barCenter.x + bar.width / 2, 392, "the bar stays inside the right edge")
        // Above the keyboard there is room for neither side: the actions scroll and leave the bar clear.
        let cramped = Placement(bubble: CGRect(x: 180, y: 250, width: 200, height: 40), area: CGSize(width: 400, height: 330), bar: bar, menu: CGSize(width: 240, height: 440), margin: 8)
        XCTAssertLessThan(cramped.menuHeight, 440)
        let menuTop = cramped.menuCenter.y - cramped.menuHeight / 2, menuBottom = cramped.menuCenter.y + cramped.menuHeight / 2
        let barTop = cramped.barCenter.y - bar.height / 2, barBottom = cramped.barCenter.y + bar.height / 2
        XCTAssertTrue(menuBottom <= barTop || menuTop >= barBottom, "the actions cover the reaction bar")
    }

    func testTheQuickReactionsComeFirstAndEveryEmojiCanBeFound() {
        XCTAssertEqual(EmojiCatalog.quick.first, "👍")
        XCTAssertFalse(EmojiCatalog.categories.contains { $0.emoji.isEmpty })
        XCTAssertTrue(EmojiCatalog.search("pizza").contains { $0.glyph == "🍕" })
    }

    func testRecentEmojiPutTheOftenAndLatelyUsedFirst() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var uses: [String: RecentEmoji.Use] = [:]
        for _ in 0..<3 { uses = RecentEmoji.adding("👍🏽", to: uses, now: start) }
        uses = RecentEmoji.adding("🎉", to: uses, now: start.addingTimeInterval(30 * 24 * 3600))
        XCTAssertEqual(RecentEmoji.ranked(uses, now: start.addingTimeInterval(30 * 24 * 3600)).first, "🎉", "a month later, a use today outweighs three old ones")
        XCTAssertEqual(RecentEmoji.ranked(uses, now: start.addingTimeInterval(30 * 24 * 3600)), ["🎉", "👍🏽"], "the skin tone stays with the glyph")
    }
}
