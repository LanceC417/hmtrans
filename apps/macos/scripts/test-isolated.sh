#!/usr/bin/env bash
# Keep all Foundation app support, UserDefaults and test keys away from real user data.
set -euo pipefail
cd "$(dirname "$0")/.."
(cd "../../pairing-core" && cargo build --release --locked)
root="$(mktemp -d /private/tmp/hmtrans-tests.XXXXXX)"
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/Library/Application Support"
export HOME="$root" CFFIXED_USER_HOME="$root" HMTRANS_ISOLATED_TEST=1
swift -e 'import Foundation; let root = URL(fileURLWithPath: ProcessInfo.processInfo.environment["HOME"]!).resolvingSymlinksInPath().path; let home = FileManager.default.homeDirectoryForCurrentUser.resolvingSymlinksInPath().path; let support = try! FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false).resolvingSymlinksInPath().path; guard home == root && support.hasPrefix(root + "/") else { print("Test HOME isolation failed"); exit(1) }'
swift test --disable-sandbox "$@"
