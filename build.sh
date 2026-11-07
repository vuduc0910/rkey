#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$PWD/.build/rust}"
cargo build --locked --release --manifest-path engine/Cargo.toml
app="$PWD/RKEY.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp mac/Info.plist "$app/Contents/Info.plist"
cp mac/Assets/RKEY.icns "$app/Contents/Resources/"
swiftc -O -warnings-as-errors -parse-as-library -import-objc-header mac/TelexBridge.h \
    mac/Shortcut.swift mac/TypingOptions.swift mac/ConfigurationView.swift mac/RKEY.swift "$CARGO_TARGET_DIR/release/librust_telex.a" \
    -o "$app/Contents/MacOS/RKEY"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
