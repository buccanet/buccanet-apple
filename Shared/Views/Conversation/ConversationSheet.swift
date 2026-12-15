import SwiftUI

/// The sheets a conversation opens over itself.
enum ConversationSheet: Identifiable {
    case people
    case addPeople
    case appearance
    case wallpaper
    case invite(String)
    case report(ReportTarget)
    case poll
    case shareContact
    case editPoll(ChatMessage)
    case event
    case forward([ChatMessage])
    case info(ChatMessage)
    case reactions(ChatMessage)
    case emoji(ChatMessage)
    case selectText(ChatMessage)
    case member(String)
    case chooseAdmin

    var id: String {
        switch self {
        case .people: "people"
        case .addPeople: "add-people"
        case .appearance: "appearance"
        case .wallpaper: "wallpaper"
        case .poll: "poll"
        case .shareContact: "share-contact"
        case let .editPoll(message): "edit-poll:\(message.id)"
        case .event: "event"
        case let .invite(link): link
        case let .report(target): "report:\(target.id)"
        case let .forward(messages): "forward:" + messages.map(\.id).joined(separator: ",")
        case let .info(message): "info:\(message.id)"
        case let .reactions(message): "reactions:\(message.id)"
        case let .emoji(message): "emoji:\(message.id)"
        case let .selectText(message): "select:\(message.id)"
        case let .member(deviceId): "member:\(deviceId)"
        case .chooseAdmin: "choose-admin"
        }
    }
}

/// The view of each sheet.
struct ConversationSheetView: View {
    @Environment(ConversationController.self) private var controller
    let sheet: ConversationSheet
    let room: RoomInfo
    let title: String

    var body: some View {
        switch sheet {
        case .people: RoomDetailsView(room: room)
        case .addPeople: AddPeopleView(room: room, title: title)
        case .appearance: AppearanceView()
        case .wallpaper: WallpaperSheet(roomId: room.roomId)
        case let .invite(link): InviteSheet(link: link)
        case let .report(target): ReportSheet(target: target)
        case .poll: PollComposer(room: room)
        case .shareContact: ShareContactSheet(room: room)
        case let .editPoll(message): PollQuestionSheet(message: message)
        case .event: EventComposer(room: room)
        case let .forward(messages): ForwardSheet(messages: messages)
        case let .info(message): MessageInfoSheet(message: message, room: room)
        case let .reactions(message): ReactionDetailsSheet(message: message)
        case let .emoji(message): EmojiPicker { controller.react($0, to: message) }
        case let .selectText(message): SelectTextSheet(text: message.text)
        case let .member(deviceId): MemberSheet(room: room, deviceId: deviceId)
        case .chooseAdmin: ChooseAdminSheet(room: room) {}
        }
    }
}
