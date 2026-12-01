# Buccanet for iPhone and Mac

The native SwiftUI app for iOS and macOS. The Rust core is built from `vendor/buccanet` into an XCFramework, and the device keys stay in the Keychain.

## Build

Needs Xcode, Rust with the `aarch64-apple-ios`, `aarch64-apple-ios-sim` and `aarch64-apple-darwin` targets, XcodeGen and `uv`.

```
git submodule update --init
./build-core.sh      # core, Swift bindings and icons, into Core/ and Shared/Assets.xcassets
xcodegen generate    # Buccanet.xcodeproj from project.yml
open Buccanet.xcodeproj
```

The core speaks protocol v2 (`/api/v2`). A device state saved by a v1 build upgrades itself on launch: it keeps its keys and leaves its v1 rooms.

## Tests

The tests run against a local v2 relay. Debug builds reach it on 8758; another port goes through the build setting, as in `BUCCANET_RELAY_URL=http://127.0.0.1:8761` on the `xcodebuild` command line.

1. `BuccanetMacTests`: a session round trip on the Mac (device, room, message, restore from the Keychain).
2. `BuccanetUITests/BuccanetUITests`: create a room and send, on the iOS simulator.
3. `BuccanetUITests/BuccanetCrossPlatformTests`: join a room created by `bucca` or the web app, read its history and reply. It takes `TEST_RUNNER_TEST_INVITE` (the whole invite link, with the `#` fragment that carries the admins' request keys), `TEST_RUNNER_TEST_ROOM_TITLE`, `TEST_RUNNER_TEST_HISTORY` and, to wait for a live answer, `TEST_RUNNER_TEST_REPLY`.

## License

Proprietary. Copyright 2026 Ilan Ohayon. All rights reserved.
