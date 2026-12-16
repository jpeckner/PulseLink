#!/usr/bin/env bash
# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

# Runs the Swift tests: ios/RunnerTests on an iPhone simulator, then
# ios/PulseLinkWatchTests on an Apple Watch simulator. Fails if a test fails,
# and if either target ran no tests. Prints each app's line coverage, leaving
# out Pigeon's and Flutter's generated Swift; coverage never fails the run.
#
# Run from anywhere on macOS: tool/test_swift.sh
# The pre-merge-checks skill runs it. CI doesn't yet: it runs on Linux until
# Milestone 10 adds a macOS job.
#
# Needs Flutter's iOS project config, which `flutter build ios --config-only`
# (or tool/regenerate.sh) writes. Each simulator is the first available one
# of its kind on the newest runtime. xcodebuild tests on a clone of it, so a
# simulator that's already open is left alone.

set -euo pipefail

cd "$(dirname "$0")/.."

if [[ ! -e ios/Flutter/Generated.xcconfig ]]; then
  echo "No ios/Flutter/Generated.xcconfig. Run 'flutter build ios --config-only' first." >&2
  exit 1
fi

# Prints the UDID of the first available simulator whose name starts with
# $2, on the newest runtime of OS $1 (iOS or watchOS), or nothing.
find_simulator() {
  xcrun simctl list devices available --json | python3 -c '
import json, re, sys

os_name, name_prefix = sys.argv[1], sys.argv[2]

def version(runtime):
    match = re.search(rf"\.{os_name}-(\d+)-(\d+)$", runtime)
    return (int(match[1]), int(match[2])) if match else None

devices = json.load(sys.stdin)["devices"]
runtimes = sorted(
    (r for r in devices if version(r) and devices[r]),
    key=version,
    reverse=True,
)
for runtime in runtimes:
    for device in devices[runtime]:
        if device["name"].startswith(name_prefix):
            print(device["udid"])
            sys.exit(0)
' "$1" "$2"
}

log=$(mktemp)
trap 'rm -f "$log"' EXIT
total=0

# Runs scheme $1's tests on simulator $2, adds the number that passed to
# $total, and prints the coverage of app $4. $3 names the tests in messages.
run_tests() {
  local scheme=$1 simulator=$2 label=$3 app=$4
  # xcodebuild won't write a result bundle over an old one.
  local results="build/ios-tests/$scheme.xcresult"
  rm -rf "$results"

  echo "==> $label on simulator $simulator"
  set +e
  # -collect-test-diagnostics never: otherwise a failing test makes
  # xcodebuild spend up to 10 minutes collecting simulator logs.
  xcodebuild test \
    -workspace ios/Runner.xcworkspace \
    -scheme "$scheme" \
    -destination "id=$simulator" \
    -derivedDataPath build/ios-tests \
    -resultBundlePath "$results" \
    -collect-test-diagnostics never \
    -enableCodeCoverage YES \
    > "$log" 2>&1
  local status=$?
  set -e

  if (( status != 0 )); then
    grep -E "^Test case '.*' failed on|error:" "$log" || true
    tail -20 "$log"
    echo "xcodebuild test failed for $label (exit $status)." >&2
    exit "$status"
  fi

  # The counts come from the result bundle rather than xcodebuild's output,
  # where lines from parallel test runs can interleave. A parameterized test
  # counts once.
  local summary passed
  summary=$(xcrun xcresulttool get test-results summary --path "$results")
  passed=$(python3 -c 'import json, sys; print(json.load(sys.stdin).get("passedTests", 0))' <<<"$summary")
  if (( passed == 0 )); then
    tail -20 "$log"
    echo "xcodebuild reported success, but no $label ran." >&2
    exit 1
  fi
  echo "$passed passed."
  total=$(( total + passed ))
  print_coverage "$results" "$app"
}

# Prints the line coverage of app $2 in result bundle $1, and its files
# below 100%. Only that app: the iPhone app's bundle also has the watch app
# it embeds, which its tests don't run. Generated files are left out: tests
# don't target them.
print_coverage() {
  xcrun xccov view --report --json "$1" | python3 -c '
import json, sys

app = sys.argv[1]

def generated(path):
    return path.endswith(".pigeon.swift") or "GeneratedPluginRegistrant" in path

for target in json.load(sys.stdin)["targets"]:
    if target["name"] != app:
        continue
    files = [f for f in target["files"] if not generated(f["path"])]
    covered = sum(f["coveredLines"] for f in files)
    executable = sum(f["executableLines"] for f in files)
    if executable == 0:
        continue
    name = target["name"]
    print(f"Coverage of {name}: {100 * covered / executable:.1f}% "
          f"({covered} of {executable} lines)")
    for f in sorted(files, key=lambda f: f["lineCoverage"]):
        if f["coveredLines"] < f["executableLines"]:
            percent, file_name = 100 * f["lineCoverage"], f["name"]
            print(f"  {percent:5.1f}%  {file_name}")
' "$2"
}

iphone=$(find_simulator iOS iPhone)
if [[ -z "$iphone" ]]; then
  echo 'No iPhone simulator is available. Add one in Xcode > Window > Devices and Simulators.' >&2
  exit 1
fi
watch=$(find_simulator watchOS 'Apple Watch')
if [[ -z "$watch" ]]; then
  echo 'No Apple Watch simulator is available. Add one in Xcode > Window > Devices and Simulators.' >&2
  exit 1
fi

run_tests Runner "$iphone" 'iPhone app tests' Runner.app
run_tests PulseLinkWatch "$watch" 'watch app tests' PulseLinkWatch.app
echo "$total tests passed."
