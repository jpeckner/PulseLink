# Dart and Flutter style and lint rules

A portable set of Dart and Flutter rules that bring Swift-like
compile-time safety to a Flutter app, with the analysis configuration and
custom lint rules that enforce them. A companion to the Swift and Kotlin
guides (`swift-style-and-lint-rules.md`, `kotlin-style-and-lint-rules.md`).
Give this file to Claude in another Flutter project and ask it to apply it.

## Instructions for Claude

When asked to apply this guide to a project:

1. Read the whole guide first. "The rules" are the source of truth; the
   configuration and lint rules under "Enforcement" back them up.
2. Add `analysis_options.yaml` and `l10n.yaml` as below, adapting the
   excludes to the project's generated code.
3. The custom lint rules are specified here, not included as code: build
   them as an analyzer plugin package in the repository (see "The custom
   lint plugin"), one rule at a time, each with tests and a probe
   violation. Ask the user before starting, since it's real work.
4. Add the rules to the project's own instructions (`CLAUDE.md` or
   equivalent).
5. Fix the existing code rule by rule, running `dart format`,
   `flutter analyze --fatal-infos --fatal-warnings` and the tests after
   each.

Ask before weakening a rule. Where one truly can't apply, ignore the lint
on that line (`// ignore: rule_name`) with a comment saying why; never
`ignore_for_file`.

## The rules

### No assertions: compile-time safety instead

Build code that can't fail at runtime because of a programmer error. This
covers, outside tests:

- the null-assertion operator `!`;
- `as` casts that can fail (use pattern matching or `is` checks instead);
- `late` variables without an initializer, which throw if read before
  they're set (a `late` variable with an initializer is just lazy, and
  fine);
- `assert`, and freezed's `@Assert`;
- throwing an `Error` (`ArgumentError`, `StateError`,
  `UnimplementedError`): Dart uses errors for bugs. Bad input gets a typed
  result or `null` instead;
- SDK calls that throw where Swift's return an optional: `.first`,
  `.last`, `.single`, `.reduce`, `.elementAt`, `.firstWhere` without
  `orElse`, `int.parse` and the other `parse` methods. Use `firstOrNull`,
  `lastOrNull`, `singleOrNull`, `elementAtOrNull`, `firstWhereOrNull`
  (`package:collection`) and `tryParse`.

Tests are exempt: `expect`, `fail`, casts and `!` are fine there.

In the rare case where there's truly no alternative, stop before writing
it: explain the case, the alternatives and why each doesn't work, and wait
for the user's sign-off. Then ignore the lint on that line with a comment
explaining why.

### Make invalid states unrepresentable

- **Value types for constrained values,** with a private constructor and a
  factory that returns `null` for anything invalid:

```dart
/// A heart rate in beats per minute that's plausible for a person: from 1
/// to [max]. The only way to get one is [tryFrom], so no code can show a
/// bpm of 0, or a corrupt 65535, as if it were a heart rate.
@immutable
final class BeatsPerMinute {
  const BeatsPerMinute._(this.value);

  static const max = 250;

  /// Returns null if [value] is below 1 or above [max].
  static BeatsPerMinute? tryFrom(int value) =>
      value >= 1 && value <= max ? BeatsPerMinute._(value) : null;

  final int value;

  @override
  bool operator ==(Object other) =>
      other is BeatsPerMinute && other.value == value;

  @override
  int get hashCode => value.hashCode;
}
```

- **Sealed classes and enums for fixed sets of cases,** never an `int`, a
  `String` or a plain abstract class. Use freezed for sealed unions with
  data, so equality, `copyWith` and `toString` are generated.
- **Untrusted input** (platform-channel messages, packets, stored data,
  network responses) is parsed into these types at the boundary, returning
  `null` or a typed failure rather than throwing.

### Switch on closed types, exhaustively

A closed type is one whose every value the compiler knows: an enum,
`bool`, a sealed class, or a nullable or record type made only of those.

- **Switch on it listing every case,** with no `default`, `_`, untyped
  variable, `Object()` or other catch-all. Then adding a case is a compile
  error at every switch that must handle it, as in Swift.
- **Don't test it for one case** with `if (x case ...)`, `is` or `==`:
  those silently skip new cases. Use a switch, with an explicit do-nothing
  case where one applies. A null check (`if (x case final y?)`,
  `x == null`) is fine.

```dart
// Not: if (state is StrapConnected) { ... }
switch (state) {
  case StrapConnected(:final strap):
    show(strap);
  case StrapConnecting() || StrapDisconnected():
    break;
}
```

### No `dynamic`

Never write `dynamic`, anywhere: parameters, return types, variables, type
arguments (`Map<String, dynamic>`), typedefs, casts. Use `Object?`, which
accepts the same values but needs a type check before use, like Swift's
`Any`. The strict language modes catch implicit `dynamic`.

### Don't drop typed results

A value of an enum or sealed type returned by a call (such as a connection
result) must be used. To discard one on purpose, assign it to `_` with a
comment saying why:

```dart
// Nothing waits for this; a failure is reported inside send().
final _ = await bridge.send(snapshot);
```

`bool` results (like `set.add(x)`) are exempt.

### Error handling

- Expected failures (Bluetooth off, permission denied, a failed write) are
  typed results, not exceptions. Data-layer code catches what packages and
  platform channels throw (specific types, `on SomeException`) and returns
  a sealed result.
- Cleanup in `close()` and `dispose()` goes in `try`/`finally`.
- Errors that shouldn't happen are reported through one injected tracker,
  never `print` or `developer.log` directly. See
  `mobile-architecture-conventions.md` for the full error-handling rules.

### Release builds show real data only

Release builds never contain fake data or debug tooling.

- Code that makes fake data or debug tools (a demo data source, a debug
  menu, an override panel) lives only in files named `debug_*.dart` or in
  `debug/` folders.
- Only one entry point reaches it, in the `!kReleaseMode` branch of
  `main()`. `kReleaseMode` is a compile-time constant, so the release
  compiler drops that branch and everything only it uses:

```dart
void main() {
  final platform = AppPlatform(...);
  if (kReleaseMode) {
    runApp(releaseApp(platform));
  } else {
    // Debug and profile builds only: demo data and the debug override.
    runApp(debugApp(platform));
  }
}
```

- A pre-merge check searches the compiled release binaries for names and
  strings from the debug files (Dart's AOT compiler keeps class names
  unless obfuscated), proving none shipped.

### User-facing text

All text shown to the user lives in an ARB file (`lib/l10n/app_en.arb`),
never in a string literal in the UI. The UI reads it through the
`AppLocalizations` class that `flutter gen-l10n` generates, so a missing or
misspelled string is a compile error and the app can be translated later.

- Every string has a description, for translators.
- Counts and dates are typed placeholders and plurals, never built by
  concatenation or interpolation in Dart.
- Read strings through an extension, `context.l10n.tryAgain`, that falls
  back to English instead of asserting where no localizations exist (a
  bare widget in a test):

```dart
extension AppLocalizationsContext on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? AppLocalizationsEn('en_US');
}
```

- Debug-only code is exempt, since release builds drop it.

### Generated code

- Generated files (`*.g.dart`, `*.freezed.dart`, platform-channel
  bindings, localization classes) are never edited by hand and are excluded
  from analysis; their sources are analyzed.
- One script (`tool/regenerate.sh`) cleans and regenerates everything:
  packages, build_runner, gen-l10n, platform-channel bindings, native
  project config. It ends by checking the result against git.
- Platform-channel bindings (such as Pigeon's) stay in the data-layer
  folder that converts them into domain types. Their generated types have
  public, mutable fields, so the rest of the app never imports them.

### Formatting

- `dart format` on everything, checked in CI.
- Every `if`, `else`, `for`, `while` and `do` body on its own line, in
  braces, even `if (x) return;`, so a line added later can't look like
  it's inside an `if` when it isn't.

### Tests

- Shuffle test order on every run (`--test-randomize-ordering-seed
  random`), in CI too, so order dependence is caught early.
- Fakes over mocks where practical: recording fakes that capture what was
  reported (`RecordingTrackerService`), failing fakes for every cleanup
  path (`FailingStrapDataSource`), and stubs for platform services. Keep
  them in `test/helpers/`.
- Every parser and state class has tests; every typed result's cases are
  tested.

## Enforcement

### `analysis_options.yaml`

```yaml
# Pinned to a specific rule set so lint changes are a deliberate upgrade,
# not a surprise when the package updates.
include: package:very_good_analysis/analysis_options.11.0.0.yaml

analyzer:
  errors:
    # very_good_analysis ignores close_sinks for its false positives. It's
    # on here: an unclosed StreamController leaks.
    close_sinks: info
  exclude:
    - build/**
    - android/**
    - ios/**
    - "**/*.g.dart"
    - "**/*.freezed.dart"
    # ADAPT: other generated code, such as Pigeon's.
    - "**/*.pigeon.dart"
    - lib/l10n/app_localizations*.dart
    # The custom lint plugin is its own package, checked separately.
    - tool/<project>_lints/**

linter:
  rules:
    # Doc comments on every public member is for published packages; still
    # document anything non-obvious.
    public_member_api_docs: false
    # With curly_braces_in_flow_control_structures, braces always.
    always_put_control_body_on_new_line: true
    # Dart generics are covariant: a List<int> passed as a List<num> throws
    # at runtime when a double is added. Flags class designs that allow it.
    unsafe_variance: true
    # A StreamController or other sink that's never closed leaks.
    close_sinks: true
    # Code nothing reachable from main() uses.
    unreachable_from_main: true
    avoid_implementing_value_types: true
    prefer_void_to_null: true
    # Off: it suggests `late` private fields, which the no-assertions rule
    # forbids.
    use_late_for_private_fields_and_variables: false

# The project's own lint rules (see below). Restart the Dart analysis
# server after changing this section.
plugins:
  <project>_lints:
    path: tool/<project>_lints
    diagnostics:
      keep_pigeon_imports_local: true
      no_assertions: true
      no_catch_all_cases: true
      no_dynamic: true
      no_hardcoded_ui_strings: true
      no_ignored_results: true
      no_nested_collection_for: true
      use_switch_on_closed_types: true
```

`very_good_analysis` 11 turns on `strict-casts`, `strict-inference` and
`strict-raw-types`, which catch implicit `dynamic` and unchecked casts the
compiler would otherwise allow. Run analysis as
`flutter analyze --fatal-infos --fatal-warnings`.

### `l10n.yaml`

```yaml
arb-dir: lib/l10n
template-arb-file: app_en.arb
output-localization-file: app_localizations.dart
output-class: AppLocalizations
# Every string needs a description, for whoever translates it later.
required-resource-attributes: true
# AppLocalizations.of returns null outside a MaterialApp; the l10n
# extension falls back to English there rather than asserting.
nullable-getter: true
format: true
```

### The custom lint plugin

No built-in lint covers most of the rules above, so they're a small
analyzer plugin package in the repository (`tool/<project>_lints/`), built
on `analysis_server_plugin` and tested with `analyzer_testing`. Each rule
is one `AnalysisRule` class with a visitor; each skips files in test
directories, and the UI-strings rule also skips debug-only files.

| Rule | Flags |
| --- | --- |
| `no_assertions` | `!` (in expressions and patterns); `as` casts whose value's static type isn't already the target type or a subtype; `late` variables without an initializer; `assert` and freezed's `@Assert`; throwing an `Error`; `.first`, `.last`, `.single`, `.reduce`, `.elementAt` on an `Iterable`; `.firstWhere`, `.lastWhere`, `.singleWhere` without `orElse`; core `parse` methods. Each message names the safe alternative. |
| `no_catch_all_cases` | A catch-all case (`default:`, `_`, `final x`, `Object()`) in a switch on a closed type. A case with a `when` guard isn't a catch-all. |
| `use_switch_on_closed_types` | A partial test of a closed type: `if (x case P)` where `P` doesn't match every non-null value; `x is T` / `x is! T` where `T` doesn't cover every value; `x == c` / `x != c` where `c` is one case (an enum constant or `const` instance). Null checks and comparing two variables are fine. |
| `no_dynamic` | Every written `dynamic`: parameters, return types, variables, type arguments, typedefs, casts, type tests. |
| `no_ignored_results` | A value of an enum or sealed type thrown away: an expression statement, the body of a `void` arrow function, or the future passed to `unawaited`. `bool` is exempt; `final _ = ...;` discards on purpose. |
| `no_nested_collection_for` | An `if` or `for` directly inside a `for` in a list, set or map literal, where Dart has no braces for it. Use `where` or `expand`. One on its own is fine. |
| `no_hardcoded_ui_strings` | A string literal shown to the user: the text of `Text` or `SelectableText`, or a named argument that's user-facing by convention (`tooltip:`, `semanticLabel:`, `label:`, `title:`), including interpolated strings, fallbacks (`name ?? 'Unnamed'`) and either branch of `? :`. Empty strings are fine. |
| `keep_pigeon_imports_local` | An import of a generated platform-channel library (`*.pigeon.dart`) from outside its own folder, and any export of one. |

The closed-type questions the rules share (is this type an enum, `bool`,
sealed, or a nullable or record type made only of those?) belong in one
shared helper.

Prove the plugin runs: a plugin that fails to load makes `flutter analyze`
report "No issues found!" anyway. Keep a probe script
(`tool/check_lint_plugin.sh`) that writes a file breaking every enabled
rule, analyzes it, checks each rule reported, and deletes the file. If a
rule is missing, rebuild the plugin's cached copy once and check again,
since the analysis server caches plugins. CI runs the probe, and the
plugin's own format, analysis and tests.
