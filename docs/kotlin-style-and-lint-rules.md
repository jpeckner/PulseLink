# Kotlin style and lint rules

A portable set of Kotlin safety rules and formatting conventions for
Android, with the detekt configuration and Gradle wiring that enforce them.
Give this file to Claude in another Android or Kotlin project and ask it to
apply it.

## Instructions for Claude

When asked to apply this guide to a project:

1. Read the whole guide first. The rules in "The rules" are the source of
   truth; the files under "Files" enforce them.
2. Add the files under "Files", adapting only what each one marks as
   project-specific: the Gradle project folder, the app module, generated
   code to skip, the probe's package, and the logging rule's one allowed
   class (or drop the `android.util.Log` bans if the project has no single
   logging type). Keep everything else as written.
3. Add the rules to the project's own instructions (its `CLAUDE.md` or
   equivalent), so they apply to every later change. The "The rules"
   section can be copied in as it is.
4. Fix the existing code until the lint script passes, then run the probe.
5. Build every variant and run the tests.

Ask before weakening a rule. Where a rule truly can't apply to a line,
suppress it on that line with a comment saying why.

## What enforces what

| Rule | Enforced by |
| --- | --- |
| No `!!` | detekt `UnsafeCallOnNullableType` |
| No `lateinit` | detekt `LateinitUsage` |
| No `else` in a `when` over a sealed class or enum | detekt `ElseCaseInsteadOfExhaustiveWhen` |
| No casts that can never succeed | detekt `UnsafeCast` |
| No unchecked `as` casts | Gradle task `checkUncheckedCasts` (`no_unchecked_cast`) |
| No `error()`, `require`, `requireNotNull`, `check`, `checkNotNull`, `TODO()` | detekt `ForbiddenMethodCall` |
| Log only through one class (optional) | detekt `ForbiddenMethodCall` (bans `android.util.Log.*`) |
| 4-space indent, one parameter per line with trailing commas | Convention (Android Studio's Kotlin style); not linted |
| Packages mirror folders, grouped by feature | Convention; not linted |

detekt runs with only the rules turned on in its config, so its many style
rules don't creep in. Every Android build (Android Studio's Run,
`./gradlew assemble…`, `flutter run` in a Flutter app) runs detekt and the
cast check, so findings fail the build with links to each line, as SwiftLint
does in Xcode. A lint script runs both, plus the unit tests, for CI. A
probe script plants a violation of every rule and fails unless each one
reports, so a linter that silently checks nothing can't pass.

These rules cover production code (`src/main`). Tests are exempt: `!!`,
casts and the like are fine there. Generated code is excluded.

## The rules

### Safety: no assertions

Build code that can't fail at runtime because of a programmer error, rather
than code that checks and crashes.

- No `!!`, unchecked `as` casts or `lateinit`. Use `?.`, `?:`, `as?` and
  constructor parameters or nullable properties instead.
- No `error()`, `require`, `requireNotNull`, `check`, `checkNotNull` or
  `TODO()`: each throws on a programmer error. Return a typed result or
  `null` instead.
- SDK calls that throw on an empty collection or bad input have safe forms:
  use `firstOrNull()`, `toIntOrNull()` and the like.
- Untrusted input (BLE packets, network data, platform-channel messages,
  stored data) returns `null` or a typed result rather than throwing.
- Write `when` on sealed classes and enums without `else`, listing every
  case, so adding a case is a compile error everywhere it must be handled.
  `else` is fine on types that can't be listed, such as `Int`:

```kotlin
// A sealed type: list every case.
when (action) {
    is ScanAction.Scan -> startScan()
    is ScanAction.Fail -> report(action.reason)
    ScanAction.Wait -> Unit
}

// An Int from the platform: `else` is the only option.
when (state) {
    BluetoothAdapter.STATE_ON -> ON
    BluetoothAdapter.STATE_OFF -> OFF
    else -> CHANGING
}
```

Where there's truly no alternative, suppress the rule on that line with
`@Suppress("RuleName")` and a comment explaining why.

### Logging through one class (optional)

If the project routes all logging and error reporting through one type
(such as an `ErrorTracker` interface with a `LogcatTracker`
implementation), nothing else logs directly: no `Log.e`, `Log.wtf`,
`Log.w`, `Log.i`, `Log.d`, `Log.v` or `Log.println` outside it. Then a crash
reporting service plugs in at one place. The one class that logs suppresses
the rule, with a comment:

```kotlin
// The one place logging straight to Logcat is allowed; see
// ForbiddenMethodCall in config/detekt.yml.
@Suppress("ForbiddenMethodCall")
class LogcatTracker : ErrorTracker {
    ...
}
```

Pass the one tracker through constructors, as a required parameter with no
default, so a missing one is a compile error. Skip this rule if the project
has no such type.

### Formatting conventions

These follow Kotlin's official coding conventions, which Android Studio
applies by default (Settings → Editor → Code Style → Kotlin → "Set from…
Kotlin style guide"). No lint checks them here; reformatting a file in
Android Studio applies them.

- Indent with 4 spaces, never tabs.
- A function, constructor or class with two or more parameters lists each
  on its own line, with a trailing comma, and `)` on its own line. One
  parameter can stay on the declaration's line:

```kotlin
fun logError(
    tag: String,
    message: String,
    error: Throwable? = null,
)

fun strapDisconnected(address: String) {
```

- Expression bodies that don't fit on one line start on the next line,
  indented one level:

```kotlin
private fun probeElseCase(probe: Probe): Int =
    when (probe) {
        Probe.A -> 1
        Probe.B -> 2
    }
```

To enforce these too, add detekt's `formatting` rule set (the
`detekt-formatting` plugin, which wraps ktlint) or run ktlint directly.

### Packages mirror folders, grouped by feature

Each folder under `src/main/kotlin` is a package of the same name, grouped
by feature rather than by kind:

```
com/example/app/MainActivity.kt          package com.example.app
com/example/app/ble/LeScan.kt            package com.example.app.ble
com/example/app/components/ErrorTracker.kt  package com.example.app.components
com/example/app/pigeon/BleApi.pigeon.kt  package com.example.app.pigeon (generated)
```

Unit tests sit in the same package as the code they test, under
`src/test/kotlin`. Generated code gets its own package, so it's easy to
exclude.

## Files

Paths below assume a standard Android Gradle project in `android/` with an
`app` module, and scripts in `tool/` at the repository root; adjust them to
the project. The Gradle snippets use Kotlin DSL (`*.gradle.kts`).

### detekt version

The config below was written for detekt 2.0 (plugin id `dev.detekt`,
version `2.0.0-alpha.6`), because detekt 1.23, the last stable release,
predates Kotlin 2.4 and Android Gradle Plugin 9. On an older toolchain,
detekt 1.23 works the same way, with two names changed:

| | detekt 2.0 | detekt 1.23 |
| --- | --- | --- |
| Plugin id | `dev.detekt` | `io.gitlab.arturbosch.detekt` |
| Task type | `dev.detekt.gradle.Detekt` | `io.gitlab.arturbosch.detekt.Detekt` |

Move to the stable 2.0 release once it's out.

### `android/settings.gradle.kts` (plugin version)

```kotlin
plugins {
    // ...the Android and Kotlin plugins...
    // Kotlin linter for the safety rules; tool/lint_kotlin.sh runs it.
    id("dev.detekt") version "2.0.0-alpha.6" apply false
}
```

### `android/config/detekt.yml`

Only the rules turned on here run, because the Gradle config sets
`buildUponDefaultConfig = false`. Project-specific parts are marked
`ADAPT`.

```yaml
# detekt rules for the hand-written Kotlin in the app: no `!!`, `lateinit`,
# impossible casts, `else` on sealed or enum `when`, functions that throw on
# a programmer error, or direct Logcat logging. tool/lint_kotlin.sh runs
# them (through Gradle's detektMain task), and tool/check_kotlin_lints.sh
# proves each still reports.
#
# app/build.gradle.kts sets buildUponDefaultConfig = false, so only the
# rules turned on here run, and detekt's style rules don't creep in. When
# adding a rule, add a violation for it to tool/check_kotlin_lints.sh.

config:
  # Fails on a misspelled rule or option, rather than ignoring it.
  validation: true

# Print only findings. tool/lint_kotlin.sh reads the file counts from the
# reports detekt writes instead.
console-reports:
  active: true
  exclude:
    - 'ProjectStatisticsReport'
    - 'ComplexityReport'
    - 'NotificationReport'
    - 'IssuesReport'
    - 'FileBasedIssuesReport'

potential-bugs:
  active: true
  # `!!`
  UnsafeCallOnNullableType:
    active: true
  # `lateinit`
  LateinitUsage:
    active: true
  # `else` in a `when` over a sealed class or enum.
  ElseCaseInsteadOfExhaustiveWhen:
    active: true
  # A cast that can never succeed. Other unchecked `as` casts are caught by
  # the checkUncheckedCasts Gradle task.
  UnsafeCast:
    active: true

style:
  active: true
  # Functions that throw on a programmer error.
  ForbiddenMethodCall:
    active: true
    methods:
      - value: 'kotlin.error'
        reason: 'Throws on a programmer error; return a typed result or null instead.'
      - value: 'kotlin.require'
        reason: 'Throws on a programmer error; return a typed result or null instead.'
      - value: 'kotlin.requireNotNull'
        reason: 'Throws on a programmer error; handle null with `?.` or `?:` instead.'
      - value: 'kotlin.check'
        reason: 'Throws on a programmer error; return a typed result or null instead.'
      - value: 'kotlin.checkNotNull'
        reason: 'Throws on a programmer error; handle null with `?.` or `?:` instead.'
      - value: 'kotlin.TODO'
        reason: 'Throws when reached; finish the code instead.'
      # ADAPT: drop these if the project has no single logging class.
      # Logging straight to Logcat, at any level, which only the tracker
      # class does.
      - value: 'android.util.Log.e'
        reason: 'Report an error that should not happen through ErrorTracker.logError.'
      - value: 'android.util.Log.wtf'
        reason: 'Report an error that should not happen through ErrorTracker.logError.'
      - value: 'android.util.Log.w'
        reason: 'Note an expected failure through ErrorTracker.logWarning.'
      - value: 'android.util.Log.i'
        reason: 'Note a normal event through ErrorTracker.logInfo.'
      - value: 'android.util.Log.d'
        reason: 'Note a normal event through ErrorTracker.logInfo.'
      - value: 'android.util.Log.v'
        reason: 'Note a normal event through ErrorTracker.logInfo.'
      - value: 'android.util.Log.println'
        reason: 'Log through ErrorTracker instead.'
```

`UnsafeCallOnNullableType`, `ElseCaseInsteadOfExhaustiveWhen` and
`ForbiddenMethodCall` need type resolution, so run detekt through its
type-resolving tasks (`detektMain`, or `detektDebug` and the like on
Android), not the plain `detekt` task, which would silently skip them.

### `android/app/build.gradle.kts`

Add the plugin, the detekt settings, the cast check, and the wiring that
runs both in every build.

```kotlin
plugins {
    id("com.android.application")
    // ...
    id("dev.detekt")
}

// ...android { }, kotlin { }, dependencies { }...

// Lints the hand-written Kotlin; see config/detekt.yml and
// tool/lint_kotlin.sh.
detekt {
    config.setFrom(rootProject.file("config/detekt.yml"))
    // Only the rules turned on in detekt.yml run.
    buildUponDefaultConfig = false
}

tasks.withType<dev.detekt.gradle.Detekt>().configureEach {
    // ADAPT: generated code, which isn't held to these rules.
    exclude("**/*.pigeon.kt")
}

// The safety rules ban unchecked `as` casts, but detekt has no rule for
// every one, so this matches them as text: `as` followed by a type, outside
// imports and comment lines. It can be fooled by `as` inside a string, but
// not by `as?`. tool/check_kotlin_lints.sh proves it reports.
val checkUncheckedCasts by tasks.registering {
    description = "Fails on an unchecked `as` cast in the app's Kotlin."
    group = "verification"
    val sources =
        fileTree("src/main/kotlin") {
            include("**/*.kt")
            // ADAPT: generated code, as above.
            exclude("**/*.pigeon.kt")
        }
    inputs.files(sources)
    doLast {
        val cast = Regex("""(^|[^A-Za-z0-9_])as\s+[A-Za-z(]""")
        val skipped = Regex("""^\s*(import |//|\*|/\*)""")
        val findings =
            sources.files.sorted().flatMap { file ->
                file.readLines().mapIndexedNotNull { index, line ->
                    if (cast.containsMatchIn(line) && !skipped.containsMatchIn(line)) {
                        "${file.path}:${index + 1}: no_unchecked_cast: " +
                            "use `as?` and handle null: ${line.trim()}"
                    } else {
                        null
                    }
                }
            }
        if (findings.isNotEmpty()) {
            findings.forEach { logger.error(it) }
            throw GradleException("Found ${findings.size} unchecked `as` cast(s).")
        }
    }
}

// Runs detekt and the cast check in every build of every variant (Android
// Studio's Run and ./gradlew assemble…), so findings fail the build. They
// appear in the Build window with links to each line.
// ADAPT: the build types, if the project has others.
tasks.configureEach {
    val variant =
        Regex("assemble(Debug|Profile|Release)").matchEntire(name)?.groupValues?.getOrNull(1)
    if (variant != null) {
        dependsOn("detekt$variant", checkUncheckedCasts)
    }
}
```

The cast check reads source text, so it can't tell a cast from the word
`as` inside a string literal on the same line. That's rare; reword the
string or split the line if it happens.

### `tool/lint_kotlin.sh`

Runs detekt (with type resolution), the cast check and the unit tests in
one Gradle call, for CI and by hand. It also fails if detekt analysed no
files or no tests ran, since a misconfigured path would otherwise pass.
Make it executable.

```bash
#!/usr/bin/env bash
# Lints the hand-written Kotlin with detekt (config/detekt.yml) and the
# checkUncheckedCasts task, and runs the unit tests. Fails on any finding
# or failing test, and if detekt analysed nothing or no tests ran. CI and
# tool/check_kotlin_lints.sh run it.

set -euo pipefail

cd "$(dirname "$0")/.."

# ADAPT: the Gradle project folder, the app module, and where that module
# builds to (a Flutter app builds to build/app at the repository root).
gradle_dir=android
module=app
build_dir="$gradle_dir/$module/build"

# The JDK for Gradle: JAVA_HOME if set, else java on the PATH, else the one
# Android Studio ships on macOS.
if [[ -z "${JAVA_HOME:-}" ]] && ! java -version > /dev/null 2>&1; then
  studio="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
  if [[ -x "$studio/bin/java" ]]; then
    export JAVA_HOME="$studio"
  else
    echo 'No JDK found. Set JAVA_HOME, or install Android Studio.' >&2
    exit 1
  fi
fi

reports="$build_dir/reports/detekt"
results="$build_dir/test-results/testDebugUnitTest"
# Deleting the reports makes Gradle rerun detekt rather than skip it as up
# to date, so the reports checked below are always from this run.
rm -rf "$reports" "$results"

status=0
echo '==> detekt, no_unchecked_cast and Kotlin unit tests'
# detektMain analyses the production Kotlin with type resolution, once per
# build variant. --continue runs every task even if one fails, so one run
# reports everything.
(cd "$gradle_dir" && ./gradlew --quiet --continue ":$module:detektMain" \
  ":$module:checkUncheckedCasts" ":$module:testDebugUnitTest") || status=1

# Guards against detekt passing because it analysed nothing.
checked=0
count=0
for report in "$reports"/*.md; do
  [[ -e "$report" ]] || continue
  count=$(sed -nE 's/^\* ([0-9]+) number of kt files$/\1/p' "$report")
  if [[ -z "$count" || "$count" == 0 ]]; then
    echo "detekt analysed no Kotlin files for $(basename "$report" .md)." >&2
    exit 1
  fi
  checked=$((checked + 1))
done
if (( checked == 0 )); then
  echo "detekt wrote no reports to $reports, so it didn't run." >&2
  exit 1
fi
echo "detekt analysed $count Kotlin files in each of $checked build variants."

# Guards against the tests passing because none ran.
tests=$(cat "$results"/*.xml 2> /dev/null |
  sed -nE 's/.*<testsuite [^>]*tests="([0-9]+)".*/\1/p' |
  awk '{ total += $1 } END { print total + 0 }')
if (( tests == 0 )); then
  echo "No Kotlin unit tests ran; expected results in $results." >&2
  exit 1
fi
echo "Kotlin unit tests: $tests ran."

exit "$status"
```

If the project has no unit tests yet, drop `testDebugUnitTest` and the test
guard until it does.

### `tool/check_kotlin_lints.sh` (the probe)

A lint that silently does nothing (a Gradle step that's skipped, a source
path that matches nothing, a misspelled or switched-off rule) passes
without checking anything. This script writes a Kotlin file that breaks
every rule, runs the real lint, and fails unless the lint failed and every
rule reported against that file. When adding a rule, add a violation for it
here. Make it executable.

```bash
#!/usr/bin/env bash
# Proves the Kotlin lint is running, and that every rule it enforces
# reports and fails the lint. Writes a probe file that breaks every rule,
# runs tool/lint_kotlin.sh, checks that it failed and that each rule
# reported, and deletes the file. The rules come from config/detekt.yml,
# plus no_unchecked_cast, so a rule added there without a violation below
# fails this check.

set -euo pipefail

cd "$(dirname "$0")/.."

# ADAPT: a path in the app module's production sources.
probe=android/app/src/main/kotlin/com/example/app/LintProbe.kt
if [[ -e "$probe" ]]; then
  echo "$probe already exists. Remove it and rerun." >&2
  exit 2
fi
# Deleted however this script ends, before anything else could build it.
trap 'rm -f "$probe"' EXIT

# One violation per rule. Add one here when adding a rule.
# ADAPT: the package line, to match the probe's folder.
cat > "$probe" <<'EOF'
// Written by tool/check_kotlin_lints.sh, which deletes it when it finishes.
package com.example.app

private sealed interface LintProbe {
    object A : LintProbe

    object B : LintProbe
}

private fun probeUnsafeCallOnNullableType(value: Int?): Int = value!!

private class ProbeLateinitUsage {
    lateinit var value: String
}

private fun probeForbiddenMethodCall(): Nothing = error("probe")

// Also ForbiddenMethodCall: logging straight to Logcat outside the tracker.
private fun probeDirectLogging(): Int = android.util.Log.i("probe", "probe")

private fun probeElseCase(probe: LintProbe): Int =
    when (probe) {
        LintProbe.A -> 1
        else -> 2
    }

// Both a cast that can never succeed (detekt's UnsafeCast) and an unchecked
// `as` (no_unchecked_cast).
private fun probeUnsafeCast(value: String): Int = value as Int
EOF

# The rules: every rule detekt.yml turns on, plus the cast check's.
config_rules="$(awk '/^  [A-Z][A-Za-z]+:$/ { sub(/:$/, "", $1); print $1 }' \
  android/config/detekt.yml)"
if [[ -z "$config_rules" ]]; then
  echo 'Found no rules in android/config/detekt.yml.' >&2
  exit 1
fi
rules="$config_rules
no_unchecked_cast"

set +e
output=$(tool/lint_kotlin.sh 2>&1)
status=$?
set -e

probe_name=$(basename "$probe")
missing=()
for rule in $rules; do
  # The rule's name ends where the match does, so one rule's name can't
  # match inside a longer one.
  grep -qE "(^|/)$probe_name:.*$rule([^A-Za-z_]|$)" <<<"$output" ||
    missing+=("$rule")
done

if (( status == 0 )) || (( ${#missing[@]} > 0 )); then
  echo "$output"
  if (( status == 0 )); then
    echo "The lint passed with a probe that breaks every rule." >&2
  fi
  if (( ${#missing[@]} > 0 )); then
    echo "Not reported: ${missing[*]}. Either the lint isn't running that" \
      "rule, or the probe in $0 has no violation for it." >&2
  fi
  exit 1
fi
for rule in $rules; do
  echo "OK: $rule reported."
done
```

`ForbiddenMethodCall` is one rule with many banned methods, so the probe
shows it reports but not that every method is banned. When adding a banned
method, check it once by hand: write a temporary file that calls it, run
the lint, see it reported, and delete the file. If the project dropped the
`android.util.Log` bans, remove `probeDirectLogging`.

## Converting an existing codebase

- Run `tool/lint_kotlin.sh` and fix the findings rule by rule:
  - `!!` becomes `?.` with a fallback (`?: return`, `?: null` and the
    like), or a `let`/`if (x != null)` block.
  - `lateinit var` becomes a constructor parameter, a nullable property, or
    a `val` built in `init`.
  - `as` becomes `as?` with the `null` case handled.
  - `error()`, `require` and `check` become an early `return` of `null` or a
    typed failure; `TODO()` gets finished.
  - `else` in a `when` over a sealed type or enum becomes the missing cases,
    with `-> Unit` for cases that do nothing.
  - Direct `Log` calls go through the tracker.
- Reformat each file with Android Studio's Kotlin style (Code → Reformat
  Code) to apply the formatting conventions.
- If moving files into feature packages, change each file's `package` line
  and add the imports the moves need, then build: the compiler lists any
  import still missing. Move generated code's output path and package in
  its generator's config, rather than by hand.

After each step, run the lint script, the probe and the tests, and build
every variant.
