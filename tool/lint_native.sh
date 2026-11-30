#!/usr/bin/env bash
# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

# Lints the hand-written Swift and Kotlin against CLAUDE.md's native-code
# rules, and runs the Kotlin unit tests. Fails on any finding or failing
# test, and if a linter or the tests don't run.
#
# Run from anywhere: tool/lint_native.sh [swift|kotlin|all]   (default: all)
# CI and the pre-merge-checks skill run it, and tool/check_native_lints.sh
# proves each rule reports. The Swift half is SwiftLint plus two checks it
# can't do: tool/check_swift_previews.py, which keeps SwiftUI previews out
# of release builds, and tool/check_swift_layout.py, which checks if and
# guard conditions, case values and the 4-space indent. The Runner and
# PulseLinkWatch targets each have
# a SwiftLint build phase that runs `swift` on every Xcode build (including
# `flutter run` and `flutter build ios`), so findings show inline in Xcode
# and fail the build.
#
# Neither linter is stored in Git; each is downloaded the first time it's
# needed and cached outside the repo:
#   - SwiftLint: the release below, checked against its SHA-256, cached in
#     ~/.cache/pulselink (or $XDG_CACHE_HOME/pulselink).
#   - detekt: Gradle fetches the version pinned in android/settings.gradle.kts
#     into its own cache (~/.gradle).

set -euo pipefail

cd "$(dirname "$0")/.."

which="${1:-all}"

# The folders .swiftlint.yml includes, for the checks SwiftLint can't do.
swift_folders=(ios/Runner ios/PulseLinkWatch ios/Shared)

# SwiftLint release, and the SHA-256 GitHub publishes for each download.
swiftlint_version=0.65.1

swiftlint_binary() {
  local asset sha
  case "$(uname -s)-$(uname -m)" in
    Darwin-*)
      asset=portable_swiftlint.zip
      sha=c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0
      ;;
    Linux-x86_64)
      asset=swiftlint_linux_amd64.zip
      sha=caeed6f4a679c35539ffaf124f6c4ab4a8416917f7d8796279dc52b74026059d
      ;;
    Linux-aarch64 | Linux-arm64)
      asset=swiftlint_linux_arm64.zip
      sha=9ffa52f478e6d8eb485d37d14715ffac90abc81c58f3370d598bf75be05605f8
      ;;
    *)
      echo "No SwiftLint download for $(uname -s) $(uname -m)." >&2
      return 1
      ;;
  esac

  local cache="${XDG_CACHE_HOME:-$HOME/.cache}/pulselink/swiftlint-$swiftlint_version-${asset%.zip}"
  if [[ ! -d "$cache" ]]; then
    local download
    download=$(mktemp -d)
    echo "Downloading SwiftLint $swiftlint_version ($asset)..." >&2
    curl -fsSL -o "$download/$asset" \
      "https://github.com/realm/SwiftLint/releases/download/$swiftlint_version/$asset"
    if ! echo "$sha  $download/$asset" | shasum -a 256 -c - > /dev/null; then
      echo "SwiftLint download doesn't match its expected SHA-256." >&2
      rm -rf "$download"
      return 1
    fi
    # Unzipped next to the cache, then moved into place, so an interrupted
    # download never leaves a half-filled cache that looks complete.
    unzip -q "$download/$asset" -d "$download/unzipped"
    mkdir -p "$(dirname "$cache")"
    mv "$download/unzipped" "$cache"
    rm -rf "$download"
  fi

  local binary
  binary=$(find "$cache" -type f -name swiftlint | head -1)
  if [[ -z "$binary" ]]; then
    echo "No swiftlint binary in $cache. Delete it and rerun." >&2
    return 1
  fi
  chmod +x "$binary"

  # On Linux, SwiftLint links against system libraries, libxml2.so.2 among
  # them, which newer distributions may not have: Ubuntu 25.10 and later
  # ship only libxml2.so.16. Name what's missing, rather than leave it to the
  # loader's error, so CI says what to fix.
  if [[ "$(uname -s)" == Linux ]] && command -v ldd > /dev/null; then
    local missing
    missing=$(ldd "$binary" 2> /dev/null | awk '/not found/ { print $1 }' | xargs)
    if [[ -n "$missing" ]]; then
      echo "SwiftLint $swiftlint_version can't run here: missing $missing." \
        'Use a Linux with libxml2.so.2, such as Ubuntu 24.04 (CI pins it' \
        'in .github/workflows/ci.yml).' >&2
      return 1
    fi
  fi
  echo "$binary"
}

lint_swift() {
  local swiftlint output
  # Explicit return: set -e doesn't stop a function called as
  # `lint_swift || status=1`, as the `all` case below does.
  swiftlint=$(swiftlint_binary) || return 1
  echo "==> SwiftLint $swiftlint_version"
  # Findings go to stdout; the "Done linting" summary goes to stderr.
  set +e
  output=$("$swiftlint" lint --strict --config .swiftlint.yml 2>&1)
  local status=$?
  set -e
  echo "$output" | grep -vE '^Linting |^Loading configuration' || true

  # SwiftLint's regex rules can't tell whether code is inside an #if, so
  # previews have their own check, on the same folders.
  echo '==> swiftui_previews_debug_only'
  python3 tool/check_swift_previews.py "${swift_folders[@]}" || status=1

  # Nor can they tell a condition's or case value's comma from one inside a
  # call, and indentation_width can't allow aligned case values, so those
  # have their own check too.
  echo '==> one_condition_per_line, one_case_value_per_line, indentation_width'
  python3 tool/check_swift_layout.py "${swift_folders[@]}" || status=1

  if (( status != 0 )); then
    return "$status"
  fi
  # Guards against a config that matches nothing: SwiftLint would pass.
  local files
  files=$(sed -nE 's/^Done linting! .* in ([0-9]+) files?\.$/\1/p' <<<"$output")
  if [[ -z "$files" || "$files" == 0 ]]; then
    echo "SwiftLint linted no files; check 'included' in .swiftlint.yml." >&2
    return 1
  fi
}

# The JDK for Gradle: JAVA_HOME if set, else java on the PATH, else the one
# Android Studio ships on macOS (which Flutter also uses).
use_jdk() {
  # `java -version` rather than `command -v java`: macOS has a placeholder
  # /usr/bin/java that only says no Java is installed.
  if [[ -n "${JAVA_HOME:-}" ]] || java -version > /dev/null 2>&1; then
    return 0
  fi
  local studio="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
  if [[ -x "$studio/bin/java" ]]; then
    export JAVA_HOME="$studio"
    return 0
  fi
  echo 'No JDK found. Set JAVA_HOME, or install Android Studio.' >&2
  return 1
}

# The Gradle wrapper (android/gradlew and gradle-wrapper.jar) and
# android/local.properties, which says where Flutter is, are gitignored:
# Flutter writes them during an Android build. A fresh checkout, such as
# CI's, has none of them, so this generates them without building anything.
use_gradle_files() {
  if [[ -x android/gradlew && -f android/gradle/wrapper/gradle-wrapper.jar &&
    -f android/local.properties ]]; then
    return 0
  fi
  if ! command -v flutter > /dev/null; then
    echo 'android/gradlew is missing, and generating it needs flutter on' \
      'the PATH.' >&2
    return 1
  fi
  echo '==> Generating the Gradle wrapper (flutter build apk --config-only)'
  flutter build apk --config-only
}

# Runs detekt and the unchecked-cast check (both Gradle tasks in
# android/app/build.gradle.kts, which also runs them in every Android
# build), and fails if either found something.
lint_kotlin() {
  # Explicit returns: set -e doesn't stop a function called as
  # `lint_kotlin || status=1`, as the `all` case below does.
  use_jdk || return 1
  use_gradle_files || return 1
  local status=0
  echo '==> detekt, no_unchecked_cast and Kotlin unit tests'
  # detektMain analyses the app's production Kotlin with type resolution,
  # which UnsafeCallOnNullableType and ElseCaseInsteadOfExhaustiveWhen need,
  # once per build variant (debug, profile and release).
  local reports=build/app/reports/detekt
  # Deleting the reports makes Gradle rerun detekt rather than skip it as up
  # to date, so the reports checked below are always from this run.
  rm -rf "$reports"
  local results=build/app/test-results/testDebugUnitTest
  rm -rf "$results"
  # Fails on any finding or failing test; the reports below are written
  # either way. --continue runs every task even if one fails, so one run
  # reports everything. testDebugUnitTest runs the JUnit tests in
  # android/app/src/test on the computer's JVM, like `flutter test`; no
  # phone or emulator is needed.
  (cd android && ./gradlew --quiet --continue :app:detektMain :app:checkUncheckedCasts \
    :app:testDebugUnitTest) || status=1

  # Guards against detekt passing because it analysed nothing, such as after
  # a change to its source paths or excludes.
  local report count checked=0
  for report in "$reports"/*.md; do
    [[ -e "$report" ]] || continue
    count=$(sed -nE 's/^\* ([0-9]+) number of kt files$/\1/p' "$report")
    if [[ -z "$count" || "$count" == 0 ]]; then
      echo "detekt analysed no Kotlin files for $(basename "$report" .md)." >&2
      return 1
    fi
    checked=$((checked + 1))
  done
  if (( checked == 0 )); then
    echo "detekt wrote no reports to $reports, so it didn't run." >&2
    return 1
  fi
  echo "detekt analysed ${count} Kotlin files in each of $checked build variants."

  # Guards against the tests passing because none ran, such as after a
  # change to the test source paths.
  local tests
  tests=$(cat "$results"/*.xml 2> /dev/null |
    sed -nE 's/.*<testsuite [^>]*tests="([0-9]+)".*/\1/p' |
    awk '{ total += $1 } END { print total + 0 }')
  if ((tests == 0)); then
    echo "No Kotlin unit tests ran; expected results in $results." >&2
    return 1
  fi
  echo "Kotlin unit tests: $tests ran."

  return "$status"
}

case "$which" in
  swift) lint_swift ;;
  kotlin) lint_kotlin ;;
  all)
    # Both run even if the first fails, so one run reports everything.
    status=0
    lint_swift || status=1
    lint_kotlin || status=1
    exit "$status"
    ;;
  *)
    echo "Usage: $0 [swift|kotlin|all]" >&2
    exit 2
    ;;
esac
