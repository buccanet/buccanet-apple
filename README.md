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

Tests: `BuccanetMacTests` (session round trip against a relay on 8758) and `BuccanetUITests` (create a room and send, on the iOS simulator).

## License

Proprietary. Copyright 2026 Ilan Ohayon. All rights reserved.
