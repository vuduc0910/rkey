#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$PWD/.build/rust}"
mkdir -p .build
cargo test --locked --manifest-path engine/Cargo.toml
swiftc -warnings-as-errors mac/Shortcut.swift mac/TypingOptions.swift tests/main.swift -o .build/shortcut-tests
.build/shortcut-tests
