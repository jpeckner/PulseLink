#!/usr/bin/env bash
# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

# Generates the Dart, Swift and Kotlin platform-channel code from each Pigeon
# contract in pigeons/, then formats the Dart output so it passes
# `dart format --set-exit-if-changed` like the rest of lib/.
#
# Run from anywhere: tool/pigeon.sh. tool/regenerate.sh and CI run it too.
#
# The generated Swift causes the concurrency warnings every iOS build shows;
# README.md's "iOS build warnings" section says why they're left alone.

set -euo pipefail

cd "$(dirname "$0")/.."

for input in pigeons/*.dart; do
  dart run pigeon --input "$input"
done
find lib -name '*.pigeon.dart' -print0 | xargs -0 dart format > /dev/null

# Debug and profile builds only (pigeons/demo_watch_api.dart): wrapped so a
# release build, whose configuration doesn't define DEMO_DATA, compiles none
# of it. Pigeon has no option for this.
demo_swift=ios/Runner/Pigeon/DemoWatchApi.pigeon.swift
{ echo '#if DEMO_DATA'; cat "$demo_swift"; echo '#endif'; } > "$demo_swift.tmp"
mv "$demo_swift.tmp" "$demo_swift"

