# Buccanet for iPhone and Mac

The native SwiftUI app for iOS and macOS. The Rust core is built from `vendor/buccanet` into an XCFramework, and the device keys stay in the Keychain.

Besides rooms, the app holds the person behind the device. Contacts come from People in a room or from a contact link, and Message opens a direct chat with one. Invitations from people who are no contact wait in the room list for Accept or Decline. Devices links a new device once both screens show the same code, joins this one to another device's person, and unlinks a device. Report, beside Block on a person and in a message's context menu, sends a reason, the person's words and the quoted messages to the Buccanet maintainers. Delete this device, in Profile, leaves every room, has the relay forget the device and erases its keys.

## Build

Needs Xcode, Rust with the `aarch64-apple-ios`, `aarch64-apple-ios-sim`, `aarch64-apple-darwin` and `x86_64-apple-darwin` targets, XcodeGen and `uv`.

```
git submodule update --init
./build-core.sh      # core, Swift bindings and icons, into Core/ and Shared/Assets.xcassets
xcodegen generate    # Buccanet.xcodeproj from project.yml
open Buccanet.xcodeproj
```

The core speaks protocol v2 (`/api/v2`). A device state saved by a v1 build upgrades itself on launch: it keeps its keys and leaves its v1 rooms.

## Languages

Every string the app shows comes from `Shared/Localizable.xcstrings`, and the Info.plist strings from `Shared/InfoPlist.xcstrings`, in English and French. A build collects the strings of the code (`SWIFT_EMIT_LOC_STRINGS`); a new one needs its French in the catalogue before it ships.

## App Store

The iPhone app and the Mac app ship as one App Store app under the bundle identifier `chat.buccanet`. `store/archive.sh` archives both in Release against https://app.buccanet.com and exports or uploads them; `store/signing.mjs` prepares the certificates and profiles. [store/APPSTORE.md](store/APPSTORE.md) holds the steps in App Store Connect, the encryption export answers and what is pending, and [store/METADATA.md](store/METADATA.md) the listing copy. Git ignores `store/build/` and the screenshots in `store/screenshots/`, which are never committed.

## Tests

The schemes BuccanetiOS and BuccanetMac run the tests of their platform. The tests run against a local v2 relay. Debug builds reach it on 8758; another port goes through the build setting, as in `BUCCANET_RELAY_URL=http://127.0.0.1:8761` on the `xcodebuild` command line.

Tests never touch the person's device item (Keychain service `chat.buccanet.device`). The UI tests launch the app with `BUCCANET_TEST_KEYCHAIN=1`, and the Mac unit tests run inside the app as an XCTest host; both keep their devices under `chat.buccanet.device.uitest`. With `TEST_RUNNER_TEST_FRESH=1`, a UI test starts the app with that test service emptied. A script that cleans test devices deletes the test service only.

1. `BuccanetMacTests`: a session round trip on the Mac (device, room, a text sent through the outbox, restore from the Keychain), and in `MessagesTests` the rules of a conversation without a relay: the outbox swapped in place, ticks that only move up, runs and the unread separator, room previews and drafts, links and the room list's times.
2. `BuccanetUITests/BuccanetUITests`: create a room and send, on the iOS simulator.
3. `BuccanetUITests/BuccanetCrossPlatformTests`: join a room created by `bucca` or the web app, read its history and reply. It takes `TEST_RUNNER_TEST_INVITE` (the whole invite link, with the `#` fragment that carries the admins' request keys), `TEST_RUNNER_TEST_ROOM_TITLE`, `TEST_RUNNER_TEST_HISTORY` and, to wait for a live answer, `TEST_RUNNER_TEST_REPLY`. With `TEST_RUNNER_TEST_ADD_CONTACT`, it then adds the room's other person from People.
4. `BuccanetUITests/ConversationUITests` and `BuccanetMacUITests/ConversationUITests`: three texts sent in a row show at once and keep their order, and a draft stays with its room, shows in the room list and comes back when the room opens again.
5. `BuccanetUITests/PeopleUITests`: contacts, direct chats, invitations and devices, each played against `bucca` profiles. `testPublishContactLink` hands out the contact link; `testContactAndDirect` adds `TEST_CONTACT` (a contact link) and messages `TEST_PEER` until `TEST_ANSWER` arrives; `testAcceptInvitation` accepts the invitation of `TEST_FROM`; `testLinkDevice` lets in the device that opened its link and waits for `TEST_DEVICE` in the list; `testJoinAsDevice` joins the person of `TEST_LINK` on a fresh device and waits for its contact `TEST_CONTACT`. `testReportMessage` reports the line `TEST_LINE` of `TEST_FROM` from its context menu with Also block on; `testDeleteDevice` deletes the device from Profile and lands on onboarding. Each variable takes the `TEST_RUNNER_` prefix. What the app hands out (contact link, device link, codes) goes to files in `TEST_OUT`, which the driving script reads while the test runs.

## License

Copyright 2026 Ilan Ohayon. Licensed under the GNU Affero General Public License 3.0 ([LICENSE](LICENSE)). Contributions are welcome under the terms in [CONTRIBUTING.md](CONTRIBUTING.md).
