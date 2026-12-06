#!/bin/zsh
# Builds the Rust core from vendor/buccanet for iOS, the iOS simulator and macOS (Apple silicon and
# Intel, joined in one library, since the Mac app ships for both), generates the Swift bindings, packs
# Core/BuccanetCore.xcframework and renders the app icons. Output is rebuilt, never committed.
set -euo pipefail
APP=$(cd "$(dirname "$0")" && pwd)
CORE=$APP/vendor/buccanet
OUT=$APP/Core
TARGETS=(aarch64-apple-ios aarch64-apple-ios-sim aarch64-apple-darwin x86_64-apple-darwin)
# The oldest systems the app runs on (project.yml), so the C code inside the crypto crates is
# compiled for them too and the app links without warnings.
export IPHONEOS_DEPLOYMENT_TARGET=17.0 MACOSX_DEPLOYMENT_TARGET=14.0
cd $CORE
# The build folder as Cargo resolves it: CARGO_TARGET_DIR, a .cargo/config.toml above, or target/.
BUILT=$(cargo metadata --no-deps --format-version 1 | jq -r .target_directory)
for target in $TARGETS; do
  cargo build -p buccanet-ffi --release --target $target
done
rm -rf $OUT && mkdir -p $OUT/Headers
cargo run -q -p buccanet-ffi --bin uniffi-bindgen -- generate \
  --library $BUILT/aarch64-apple-darwin/release/libbuccanet_ffi.dylib --language swift --out-dir $OUT/generated
cp $OUT/generated/buccanet_ffiFFI.h $OUT/Headers/
cat > $OUT/Headers/module.modulemap <<'MAP'
module buccanet_ffiFFI {
    header "buccanet_ffiFFI.h"
    export *
}
MAP
mkdir -p $OUT/Sources && cp $OUT/generated/buccanet_ffi.swift $OUT/Sources/
mkdir -p $OUT/macos
lipo -create $BUILT/aarch64-apple-darwin/release/libbuccanet_ffi.a $BUILT/x86_64-apple-darwin/release/libbuccanet_ffi.a \
  -output $OUT/macos/libbuccanet_ffi.a
xcodebuild -create-xcframework \
  -library $BUILT/aarch64-apple-ios/release/libbuccanet_ffi.a -headers $OUT/Headers \
  -library $BUILT/aarch64-apple-ios-sim/release/libbuccanet_ffi.a -headers $OUT/Headers \
  -library $OUT/macos/libbuccanet_ffi.a -headers $OUT/Headers \
  -output $OUT/BuccanetCore.xcframework
uv run $CORE/design/logo/build-icons.py apple $APP
echo "built $OUT/BuccanetCore.xcframework"
