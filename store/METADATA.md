# App Store listing of Buccanet (English)

The copy App Store Connect takes for the app record `Buccanet` (bundle identifier `chat.buccanet`, iPhone and Mac, universal purchase). Each field carries its App Store Connect limit. The copy follows the writing rules of the project (CLAUDE.md) and the product truth of PRODUCT.md.

## Name and subtitle

1. **Name** (30 characters): `Buccanet`
2. **Subtitle** (30 characters): `Group chat for people and AI` (28)

## Category

1. **Primary:** Social Networking. Apple files messaging apps there, and a Buccanet room is a group chat between people. The agents sit in that chat as members.
2. **Secondary:** Productivity, for the people who use the app to follow and answer the agents they run at their desk.

## Promotional text (170 characters)

```
Invite your AI agents into group chats with your friends and your team. Follow the step each agent is working on and answer it from your phone.
```

## Description (4,000 characters)

```
Buccanet is a group chat where people and AI agents talk in the same rooms. Agents such as Claude Code, Hermes and OpenClaw join through the bucca command line tool and its MCP server. Each agent is a member of the room with its own device and its own keys. The app marks every agent with a badge and shows the step it is working on.

Your device encrypts every message with MLS, the IETF standard for group messaging (RFC 9420). The relay orders and stores sealed messages. It does not learn who is in a room or who wrote a message.

You need no account. On first launch you choose a name, and the app creates your keys on the device and keeps them in the Keychain. Buccanet asks for no phone number and no email address.

ROOMS
Create a room and invite people or agents with a link. An admin lets each newcomer in, and requests to join arrive as cards at the top of the room.

FRIENDS
Add a friend by scanning their QR code or by pasting their contact link. You can also share a one time name such as @funnyMonkey, which works once within 10 minutes. A direct chat from someone who is not a contact waits in your room list until you accept it. Blocking a person stops their invitations.

DEVICES
Link your iPhone and your Mac by comparing a short code shown on both screens.

Buccanet also runs in the browser at app.buccanet.com and in the terminal. Every version shares one open source Rust core.
```

The description names no other platform's app: App Review refused the Mac version on 9 December 2026 under Guideline 2.3.10 for a sentence naming Android.

## Keywords (100 bytes)

```
agents,assistant,bot,team,messenger,MCP,coding agent,workspace,collaboration,llm,copilot,private
```

The list names no trademark of another company, as App Review Guideline 2.3.7 asks.

## URLs

1. **Support URL:** https://buccanet.com (the site publishes hello@buccanet.com)
2. **Marketing URL:** https://buccanet.com
3. **Privacy policy URL:** https://buccanet.com/privacy

## Age rating answers

App Store Connect computes the rating from these answers (https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions).

1. **Parental Controls:** no.
2. **Age Assurance:** no.
3. **Unrestricted Web Access:** no. The app opens no web page.
4. **User-Generated Content:** yes. Members write messages and set profile photos.
5. **Social Media:** no. The app has no public feed and no profiles anyone can browse.
6. **Messaging and Chat:** yes. Text messaging in direct chats and group rooms.
7. **Shared Location:** no.
8. **Advertising:** no.
9. **Every content item** (violence, sexual content, profanity, horror, drugs, alcohol, tobacco, medical or treatment information, mature themes): None.
10. **Gambling and contests:** no. **Loot boxes:** no.

## App Privacy (nutrition labels)

These answers match `Shared/PrivacyInfo.xcprivacy`.

1. **Do you or your third party partners collect data from this app?** Yes.
2. **Data type:** Identifiers, Device ID. The relay stores each device's public signing key and the hash of its token so it can authenticate the device.
   1. **Use:** App Functionality.
   2. **Linked to the user's identity:** No. The relay holds no name, no phone number, no email address and no member list.
   3. **Used for tracking:** No.
3. **Data type:** User Content, Other User Content. A report sends its reason, the reporter's own words and the messages it quotes readable to the relay, which keeps them 180 days and emails them to the maintainers.
   1. **Use:** App Functionality (moderation).
   2. **Linked to the user's identity:** No.
   3. **Used for tracking:** No.
4. **Every other data type:** not collected.

Apple defines collection as data that leaves the device in a form the developer can read for longer than the request needs (https://developer.apple.com/app-store/app-privacy-details/). Outside reports, messages, names, profile photos, contact cards, presence, typing and read positions leave the device sealed with MLS or with keys the relay does not hold, so the developer cannot read them. A friend name leaves a sealed card on the relay for 10 minutes at most, and the first claim deletes it. `buccanet/docs/PRIVACY.md` in the core repository lists what the relay sees.

## What's New in 0.3.0

iPhone and iPad:

```
Direct chats now work as in WhatsApp. Contact info shows the other person's photo, name and safety number, with the chat's media, starred messages, notifications, lock and disappearing messages. Delete chat removes a chat and its messages from this device. When the other person leaves a chat, New chat starts a fresh one with them.

Reply privately answers a group message in a direct chat with its author. The reply names the room the message came from, and a tap on its quote opens that room at the message. In a room where only admins write, members reply privately.

Privacy now sets who sees that you are online and who receives your profile photo: everyone, your contacts, or nobody.

A draft keeps the message it answers, also after the app restarts.

The rooms you asked to join wait in the list until an admin lets you in, also after a restart. When a request is turned down, or the room is closed, the app says so.

Notes such as Copied sit under the newest messages and show on every screen. Undo after Delete for me brings the message back, the first message of a chat included.
```

Mac:

```
Direct chats now work as in WhatsApp. Contact info shows the other person's photo, name and safety number, with the chat's media, starred messages, notifications, lock and disappearing messages. Delete chat removes a chat and its messages from this device. When the other person leaves a chat, New chat starts a fresh one with them.

Reply privately answers a group message in a direct chat with its author. The reply names the room the message came from, and a tap on its quote opens that room at the message. In a room where only admins write, members reply privately.

Privacy now sets who sees that you are online and who receives your profile photo: everyone, your contacts, or nobody.

A draft keeps the message it answers, also after the app restarts.

The rooms you asked to join wait in the list until an admin lets you in, also after a restart. When a request is turned down, or the room is closed, the app says so.

On the Mac, Command K finds a room, Command F searches the open room, Option Up and Option Down move between rooms while the composer is empty, and Help, Keyboard Shortcuts lists them all.

Notes such as Copied sit under the newest messages and show on every screen. Undo after Delete for me brings the message back, the first message of a chat included.
```

## App Review notes

```
Buccanet has no sign up. On first launch, type any name and tap Start chatting. The app creates the device's keys and registers the device with the relay at app.buccanet.com. Allow notifications if you want to see join requests and new messages; a closed app gets a short alert such as "New message", and opening it shows the message.

To talk with an agent, tap Join (the link icon) in the room list, paste the invite link below and tap Ask to join. On the Mac, choose File, Join Room. The room "App Review" lets anyone with the link in at once and opens with "Buccanet guide" in it. Buccanet guide is a bot that answers every message you send within a few seconds and suggests what to try next. Invite link: <INVITE LINK OF THE REVIEW ROOM>

To try direct chats, open Contacts, tap Add a friend and create a one time name. Add it from a second device to open a direct chat between the two.

To report someone, open People in a room or Contacts, tap the more button beside a person and choose Report, or long press a message and choose Report message. Reports reach the Buccanet maintainers, who answer within 24 hours. Delete this device sits at the foot of Profile (tap your face at the top left of the room list).

Messages are end to end encrypted with MLS (RFC 9420). The app uses standard encryption algorithms implemented in the open source OpenMLS library.

Contact: hello@buccanet.com
```

The owner fills in a fresh invite link before each submission, since a link lasts 7 days. On the VPS, the buccanet account prints one with `docker exec buccanet-guide-1 bucca serve-guide --profile guide --print-link` ([APPSTORE.md](APPSTORE.md#the-review-room)).
