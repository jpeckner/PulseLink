# Swift style and lint rules

A portable set of Swift formatting and safety rules, with the SwiftLint
configuration and helper scripts that enforce them. Give this file to Claude
in another Swift project and ask it to apply it.

## Instructions for Claude

When asked to apply this guide to a project:

1. Read the whole guide first. The rules in "The rules" are the source of
   truth; the files under "Files" enforce them.
2. Add the files under "Files", adapting only what each one marks as
   project-specific: the folders to lint, generated files to skip, and the
   logging rule's one allowed file (or drop that rule if the project has no
   single logging type). Keep everything else as written.
3. Add the rules to the project's own instructions (its `CLAUDE.md` or
   equivalent), so they apply to every later change. The "The rules"
   section can be copied in as it is.
4. Convert the existing code to the rules, using "Converting an existing
   codebase" below, then run the lint script and the probe until both pass.
5. Build the apps and run the tests: renaming parameter labels changes
   every call site, and the compiler is the only full check for that.

Ask before weakening a rule. Where a rule truly can't apply to a line,
disable it on that line (or around that block) with a comment saying why.

## What enforces what

| Rule | Enforced by |
| --- | --- |
| No force unwraps, `as!`, `try!`, implicitly unwrapped optionals | SwiftLint built-in rules |
| No assertions (`fatalError`, `precondition`, `assert`) | SwiftLint custom rule `no_assertions` |
| No `default:` on your own enums | SwiftLint custom rule `no_catch_all_cases` |
| Log only through one type (optional) | SwiftLint custom rule `no_direct_logging` |
| SwiftUI previews only in debug builds | `check_swift_previews.py` (`swiftui_previews_debug_only`) |
| 4-space indent | `.editorconfig`, Xcode settings, `check_swift_layout.py` (`indentation_width`) |
| One parameter per line, with `(` and `)` on their own lines | SwiftLint `multiline_parameters`, `multiline_parameters_brackets` |
| Every parameter has an argument label | SwiftLint custom rule `no_unnamed_parameters` |
| `if`/`guard`: one condition per line | `check_swift_layout.py` (`one_condition_per_line`) |
| Empty line after a closing brace | SwiftLint custom rule `blank_line_after_closing_brace` |
| `switch`: one value per line, aligned | `check_swift_layout.py` (`one_case_value_per_line`) |
| `switch`: body on the line below the case | SwiftLint `switch_case_on_newline` |
| `switch`: empty line between cases | SwiftLint `vertical_whitespace_between_cases` |
| Protocol conformances in their own extension | Code review (no lint can check it) |

The lint script runs SwiftLint (`--strict`, so any finding fails) and both
Python checks. An Xcode build phase runs the lint script on every build, so
findings show inline as errors and fail the build. A probe script plants a
violation of every rule and fails unless each one reports, so a linter that
silently checks nothing can't pass.

These rules cover app code. Tests are left out of `included`, because tests
may use `!`, `try!` and the like; they should still follow the formatting
rules, unchecked. Generated code is excluded entirely.

## The rules

### Safety: no assertions

Build code that can't fail at runtime because of a programmer error, rather
than code that checks and crashes.

- No `!` force unwraps, `as!` casts, implicitly unwrapped optionals
  (`Type!`) or `try!`. Use `if let`, `guard let`, `as?` and `try?` or
  `do`/`catch`.
- No `fatalError`, `precondition`, `preconditionFailure`, `assert` or
  `assertionFailure`. Return an optional or a typed result instead.
- Untrusted input (network data, platform-channel messages, stored data)
  returns `nil` or a typed result rather than failing.
- Make invalid states unrepresentable with enums and value types.
- Switch on your own enums without `default`, listing every case, so adding
  a case is a compile error everywhere it must be handled. The
  `@unknown default` Swift requires for Apple's enums is fine, with a
  comment saying what it does and why.

Where there's truly no alternative, disable the rule on that line with a
comment explaining why.

### Logging through one type (optional)

If the project routes all logging and error reporting through one type
(such as an `ErrorTracker` protocol with an `OSLogTracker` implementation),
nothing else logs directly: no `Logger` at any level, `os_log` or `NSLog`
outside that type's file. Then a crash reporting service plugs in at one
place. Skip this rule if the project has no such type.

### Protocol conformances in their own extension

Declare a protocol conformance in its own extension whenever it adds
anything (methods, properties, initializers or subscripts):

```swift
final class CentralScan: NSObject {
    ...
}

extension CentralScan: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        ...
    }
}
```

Each protocol's members then sit together, apart from the type's own. A
conformance that adds nothing, such as `Equatable` synthesized for an enum,
can stay on the type's declaration. No lint checks this, so reviews do.

### SwiftUI previews only in debug builds

Put every `#Preview`, `PreviewProvider` and `PreviewModifier`, and the
sample data and helpers only previews use, inside `#if DEBUG` ... `#endif`,
usually one block at the end of the file. Only the Debug build
configuration defines `DEBUG` (Xcode's default), so preview code never
ships. The preview check reports a preview outside `#if DEBUG`; nothing
marks a helper as preview-only, so reviews check those.

### Indentation

Indent with 4 spaces, never tabs. Each line is indented 4 more than the
line above, the same, or back to an earlier level. The one exception is a
`switch` case's aligned values (below).

### Parameters: one per line

A function, method or initializer with two or more parameters lists each on
its own line, with `(` ending the first line and `)` starting the line after
the last parameter:

```swift
func valueReceived(
    id: UUID,
    characteristicId: String,
    value: Data?
) {
```

One parameter can stay on the declaration's line:
`func strapConnected(id: UUID) {`.

### Parameters: every one has an argument label

Every parameter of your own functions, methods, initializers and subscripts
has an argument label, never `_`, so each call names its arguments:

```swift
finish(outcome: .connected)
let action = ScanAction(state: central.state)
tracker.logError(message: "Couldn't connect", category: "BLE", error: error)
```

Use the parameter's name as its label unless a clearer one exists. Some
calls read a little redundantly (`BeatsPerMinute(value: value)`); that's
the cost of naming everything.

Where a framework protocol sets the labels, such as a CoreBluetooth,
WatchConnectivity or UIKit delegate method, keep its `_` and disable the
rule around that conformance, with a comment naming the protocol. This is
easy when conformances sit in their own extensions:

```swift
// CBPeripheralDelegate sets these methods' parameter labels, including
// `_`.
// swiftlint:disable no_unnamed_parameters
extension StrapConnection: CBPeripheralDelegate {
    ...
}

// swiftlint:enable no_unnamed_parameters
```

Put the disable comment above the extension's doc comment, so the doc
comment stays attached to the extension.

This rule covers parameters you declare. Enum cases with unlabeled
associated values (`case measured(Int, measuredAt: Date)`) and calls to
Apple's own APIs are unaffected.

### `if` and `guard` conditions

The first condition of an `if` or `guard` starts on the keyword's line. One
with two or more comma-separated conditions puts each later one on its own
line, indented one level, with `{` (for `if`) or `else` (for `guard`)
starting the line after the last:

```swift
guard let sink,
    let central
else {
    return
}

if let central,
    central.isScanning
{
    central.stopScan()
}

} else if characteristicId == batteryLevel.uuidString,
    let percent = Self.batteryPercent(from: value)
{
```

A single condition can share its line with the `{` or `else`, even when it
spans lines, and `&&` inside a condition doesn't make it two.

### An empty line after a closing brace

Leave an empty line after a `}` that ends its line, unless the next line
closes or continues something: another `}` (such as the end of the
method), `)`, `]`, a `.modifier` chain, a `,`, or `#else`, `#elseif` or
`#endif`. A comment after a `}` needs the empty line too.

```swift
guard let sink else {
    return
}

let found = BleStrapFound(id: id)
VStack {
    Text("72")
}
.padding()
```

### `switch` statements

A case with two or more values puts each on its own line, aligned with the
first (this is the one place lines aren't on the 4-space grid). A case's
body starts on the line below its `case` or `default`, never after the
colon. Every `case` and `default` but the first has an empty line above it
(above its comment, if it has one):

```swift
switch state {
case .poweredOn:
    self = .scan

case .poweredOff:
    self = .fail(.poweredOff)

case .unknown,
     .resetting:
    self = .wait

@unknown default:
    // Swift requires this for an enum Apple may add cases to. A state
    // added in a later iOS can't be acted on, so wait for the next one.
    self = .wait
}
```

This applies to `switch` expressions too:

```swift
var iconName: String {
    switch self {
    case .debug:
        "AppIcon-Debug"

    case .release:
        "AppIcon"
    }
}
```

Enum declarations (`enum E { case a, b }`) and `if case` patterns aren't
`switch` cases, so these rules don't apply to them.

## Files

Paths below assume the scripts live in `tool/` at the repository root and
the Xcode project is in `ios/`; adjust them to the project.

### `.editorconfig`

Xcode 16 and later read this, as do most other editors.

```ini
# Editor settings that Xcode and most other editors read. Swift is indented
# with 4 spaces, as the Xcode project also sets; tool/check_swift_layout.py
# checks it.
root = true

[*.swift]
indent_style = space
indent_size = 4
tab_width = 4
```

### Xcode project settings

Also set the indent in the Xcode project itself: select the project's top
group in the Project navigator, open the File inspector, and set Indent
Using to Spaces, Widths to 4 and 4. That writes these keys on the top
`PBXGroup` in `project.pbxproj`, which you can also add by hand (Xcode keeps
the keys in alphabetical order):

```
indentWidth = 4;
sourceTree = "<group>";
tabWidth = 4;
usesTabs = 0;
```

### `.swiftlint.yml`

Tested with SwiftLint 0.65.1. Only the listed rules run, so SwiftLint's
other style rules don't creep in. Project-specific parts are marked
`ADAPT`.

```yaml
# SwiftLint rules for the hand-written Swift in the app: safety rules (no
# force unwraps, casts or tries, no assertions, no catch-all cases), the
# logging rule, and the formatting rules. tool/lint_swift.sh runs this with
# --strict, so any finding fails, and tool/check_swift_lints.sh proves each
# rule still reports.
#
# Only these rules run, so SwiftLint's other style rules don't creep in.
# tool/check_swift_layout.py (run by tool/lint_swift.sh) checks what
# SwiftLint can't: if and guard condition lists, switch case values, and
# the 4-space indent, in place of SwiftLint's indentation_width rule, which
# can't allow case values aligned under the first. When adding a rule, add
# a violation for it to tool/check_swift_lints.sh.

# ADAPT: the app's source folders. Tests are left out: they may use `!`,
# `try!` and the like.
included:
  - Sources/App
  - Sources/Shared

# ADAPT: generated code, which isn't held to these rules.
excluded:
  - Sources/App/Generated

only_rules:
  - force_unwrapping
  - force_cast
  - force_try
  - implicitly_unwrapped_optional
  - multiline_parameters
  - multiline_parameters_brackets
  - switch_case_on_newline
  - vertical_whitespace_between_cases
  - custom_rules

# A declaration with two or more parameters lists one per line. One
# parameter can stay on the declaration's line.
multiline_parameters:
  allows_single_line: false
  severity: error

# When the parameters are on their own lines, so are the brackets: `(` ends
# the declaration's first line and `)` starts the line after the last one.
multiline_parameters_brackets:
  severity: error

# A case's body starts on the line below its `case` or `default`, never
# after the colon, as in `case .debug: return "AppIcon-Debug"`.
switch_case_on_newline:
  severity: error

# An empty line above each case and default of a switch, other than the
# first. (It skips a case whose body shares its line, which
# switch_case_on_newline rules out.)
vertical_whitespace_between_cases:
  severity: error

custom_rules:
  no_assertions:
    name: No assertions
    regex: '\b(fatalError|precondition|preconditionFailure|assert|assertionFailure)\s*\('
    # Code only, not comments or strings that mention these.
    match_kinds:
      - identifier
    message: >-
      Assertions are banned in app code; return an optional or a typed
      result instead.
    severity: error

  # ADAPT: drop this rule if the project has no single logging type.
  no_direct_logging:
    name: No direct logging
    # Logger at any level, and os_log and NSLog, outside the one type that
    # logs.
    regex: '\.(log|trace|debug|info|notice|error|warning|fault|critical)\s*\(\s*("|level:)|\b(os_log|NSLog)\s*\('
    # ADAPT: the file of the one type that may log.
    excluded: 'Sources/Shared/ErrorTracker\.swift'
    # Code only, not comments that mention these.
    match_kinds:
      - identifier
      - string
    message: >-
      Log through the project's error tracker, not Logger, os_log or NSLog
      directly.
    severity: error

  blank_line_after_closing_brace:
    name: Blank line after closing brace
    # A `}` that ends its line, followed by a line that isn't blank. Exempt
    # when the next line closes or continues something: another `}` (such
    # as the end of the method), `)`, `]`, a `.modifier` chain, a `,`, or
    # `#else`, `#elseif` or `#endif`. Braces in comments and strings (such
    # as JSON in a multi-line string) don't count.
    regex: '\}[ \t]*\n[ \t]*(?:(?=[^\s})\].,#])|#(?!else\b|elseif\b|endif\b))'
    excluded_match_kinds:
      - comment
      - comment.mark
      - comment.url
      - doccomment
      - doccomment.field
      - string
    message: >-
      Leave an empty line after a closing brace, unless the next line
      closes or continues something.
    severity: error

  no_unnamed_parameters:
    name: No unnamed parameters
    # A `_` argument label on a function, initializer or subscript
    # parameter, so callers must name each argument. multiline_parameters
    # puts a parameter either on the declaration's line (when it's the only
    # one) or on a line of its own, so these two forms cover every one.
    regex: '(\b(func[ \t]+[^\s(<]+|init[?!]?|subscript)[ \t]*(<[^>]*>)?\([ \t]*|^[ \t]*)_[ \t]+[A-Za-z_]\w*[ \t]*:'
    excluded_match_kinds:
      - comment
      - comment.mark
      - comment.url
      - doccomment
      - doccomment.field
      - string
    message: >-
      Give every parameter an argument label, so each call names its
      arguments. Where a framework protocol requires `_` (such as a
      delegate method), disable this rule around that conformance with a
      comment saying why.
    severity: error

  no_catch_all_cases:
    name: No catch-all cases
    # `default:` but not `@unknown default:`, which Swift requires for
    # Apple's enums.
    regex: '(?<!@unknown )\bdefault\s*:'
    match_kinds:
      - keyword
    message: >-
      List every case instead of `default`, so a new case is a compile
      error. For a type that can't be listed (such as Int), disable this
      rule on that line with a comment saying why.
    severity: error
```

`no_unnamed_parameters` relies on `multiline_parameters`: without it, a
second parameter could share a line with the first and slip past the regex.
Keep the two together.

### `tool/check_swift_layout.py`

Checks the three rules SwiftLint can't: `one_condition_per_line`,
`one_case_value_per_line` and `indentation_width`. SwiftLint's regex rules
can't tell a condition's or case value's comma from one inside a call such
as `f(a, b)`, and its own `indentation_width` rule has no way to allow
aligned case values, so this replaces it. It reads Swift as tokens,
skipping comments and every kind of string literal (plain, raw and
multi-line), and follows SwiftLint's indentation algorithm. Python 3, no
dependencies. Make it executable.

```python
#!/usr/bin/env python3
"""Checks the Swift layout rules that SwiftLint can't.

Usage: check_swift_layout.py <folder or .swift file> [...]

- one_condition_per_line: the first condition of an `if` or `guard` starts
  on the keyword's line. When there are two or more comma-separated
  conditions, each later one is on its own line, and the `{` (for `if`) or
  `else` (for `guard`) starts the line after the last condition. A single
  condition can share the line with its `{` or `else`, even if it spans
  lines, and `&&` inside a condition doesn't count as a second one.

      guard let sink,
          let central
      else {
          return
      }

- one_case_value_per_line: a `switch` case with two or more values puts
  each on its own line, aligned with the first:

      case .notActivated,
           .inactive:

- indentation_width: each line is indented 4 spaces more than the last
  valid line, the same, or less by a multiple of 4, as SwiftLint's rule of
  that name checks; the first line isn't indented. Aligned case values are
  the one exception, and one_case_value_per_line checks those instead.
  Text inside multi-line strings isn't checked.

This reports each finding in SwiftLint's format, so Xcode shows it inline,
and exits 1 if it reports anything.

SwiftLint's regex rules can't tell a condition's comma, or a case value's,
from one inside a call such as `f(a, b)`, and its indentation_width rule
has no way to allow aligned case values, hence this script. It reads
Swift as tokens, skipping comments and string literals (including raw and
multi-line ones), and splits lists on commas outside brackets.
tool/lint_swift.sh runs it with SwiftLint, on the same folders.
"""

import os
import sys

# ADAPT: suffixes of generated Swift files to skip, such as ".pigeon.swift".
GENERATED_SUFFIXES = ()

OPENING = {"(": ")", "[": "]", "{": "}"}
INDENT = 4


def swift_files(paths):
    for path in paths:
        if os.path.isfile(path):
            yield path
            continue
        for folder, _, names in os.walk(path):
            for name in sorted(names):
                if name.endswith(".swift") and not name.endswith(GENERATED_SUFFIXES):
                    yield os.path.join(folder, name)


class Tokenizer:
    """Splits Swift source into (text, line, column) tokens: words, and
    single punctuation characters. Comments and string literals are skipped,
    except that the code inside string interpolations is tokenized, so its
    brackets stay balanced. Compiler directives (`#if` and the like) are
    skipped to the end of their line."""

    def __init__(self, source):
        self.source = source
        self.i = 0
        self.line = 1
        self.line_start = 0
        self.tokens = []
        # Lines inside multi-line string literals, which hold text, not code.
        self.string_lines = set()

    def advance(self, count=1):
        for _ in range(count):
            if self.source[self.i] == "\n":
                self.line += 1
                self.line_start = self.i + 1
            self.i += 1

    def at(self, text):
        return self.source.startswith(text, self.i)

    def run(self):
        self.code(stop_at_close_paren=False)
        return self.tokens

    def code(self, stop_at_close_paren):
        """Reads code until the end, or, inside an interpolation, until its
        closing parenthesis (which it consumes)."""
        depth = 0
        source = self.source
        while self.i < len(source):
            ch = source[self.i]
            if ch == "\n" or ch.isspace():
                self.advance()
            elif self.at("//"):
                while self.i < len(source) and source[self.i] != "\n":
                    self.advance()
            elif self.at("/*"):
                self.block_comment()
            elif ch == "#" and self.directive_starts_here():
                while self.i < len(source) and source[self.i] != "\n":
                    self.advance()
            elif ch == '"' or (ch == "#" and self.raw_string_starts_here()):
                self.string()
            elif ch.isalnum() or ch == "_":
                start, line, column = self.i, self.line, self.i - self.line_start + 1
                while self.i < len(source) and (source[self.i].isalnum() or source[self.i] == "_"):
                    self.advance()
                self.tokens.append((source[start:self.i], line, column))
            else:
                if stop_at_close_paren:
                    if ch == "(":
                        depth += 1
                    elif ch == ")":
                        if depth == 0:
                            self.advance()
                            return
                        depth -= 1
                self.tokens.append((ch, self.line, self.i - self.line_start + 1))
                self.advance()

    def block_comment(self):
        # Swift's block comments nest.
        nesting = 0
        while self.i < len(self.source):
            if self.at("/*"):
                nesting += 1
                self.advance(2)
            elif self.at("*/"):
                nesting -= 1
                self.advance(2)
                if nesting == 0:
                    return
            else:
                self.advance()

    def directive_starts_here(self):
        before = self.source[self.line_start:self.i]
        word = self.source[self.i + 1:self.i + 8]
        return before.strip() == "" and word.split(" ")[0].rstrip() in (
            "if", "elseif", "else", "endif", "warning", "error", "sourceLocation",
        )

    def raw_string_starts_here(self):
        j = self.i
        while j < len(self.source) and self.source[j] == "#":
            j += 1
        return j < len(self.source) and self.source[j] == '"'

    def string(self):
        hashes = 0
        while self.source[self.i] == "#":
            hashes += 1
            self.advance()
        multiline = self.at('"""')
        quote = '"""' if multiline else '"'
        self.advance(len(quote))
        first_line = self.line
        closing = quote + "#" * hashes
        interpolation = "\\" + "#" * hashes + "("
        while self.i < len(self.source):
            if self.at(closing):
                if multiline:
                    self.string_lines.update(range(first_line + 1, self.line))
                self.advance(len(closing))
                return
            if self.at(interpolation):
                self.advance(len(interpolation))
                self.code(stop_at_close_paren=True)
            elif hashes == 0 and self.source[self.i] == "\\":
                self.advance(2)
            else:
                self.advance()


def split_list(tokens, start, is_end):
    """Splits tokens[start:] on commas outside brackets, up to the first
    token outside brackets for which is_end(text) is true. Returns the items
    as lists of tokens, and the end token (None if there isn't one)."""
    items, current, stack = [], [], []
    for token in tokens[start:]:
        text = token[0]
        if not stack and is_end(text):
            if current:
                items.append(current)
            return items, token
        if text in OPENING:
            stack.append(OPENING[text])
        elif stack and text == stack[-1]:
            stack.pop()
        if not stack and text == ",":
            items.append(current)
            current = []
        else:
            current.append(token)
    return items, None


def condition_findings(path, tokens):
    rule = "one_condition_per_line"
    for index, (text, line, column) in enumerate(tokens):
        if text not in ("if", "guard"):
            continue
        terminator = "{" if text == "if" else "else"
        conditions, end = split_list(tokens, index + 1, lambda word: word == terminator)
        if end is None or not conditions:
            continue
        statement = "an `if`" if text == "if" else "a `guard`"
        if conditions[0][0][1] != line:
            yield (
                f"{path}:{line}:{column}: error: The first condition of {statement} "
                f"starts on the `{text}` line ({rule})"
            )
        elif len(conditions) > 1 and not (
            end[1] > conditions[-1][-1][1]
            and all(
                current[0][1] > previous[-1][1]
                for previous, current in zip(conditions, conditions[1:])
            )
        ):
            yield (
                f"{path}:{line}:{column}: error: {statement.capitalize()} with two or more "
                f"conditions puts each on its own line, with `{terminator}` starting the "
                f"line after the last ({rule})"
            )


def switch_cases(tokens):
    """Yields the index of each `case` token that labels a switch case, as
    opposed to an enum case or an `if case` pattern: one directly inside a
    switch's braces."""
    braces = []  # For each open `{`, whether it's a switch's body.
    switch_depth = None  # Bracket depth at a `switch` whose `{` is still to come.
    depth = 0  # Open ( and [.
    for index, (text, _, _) in enumerate(tokens):
        if text == "switch":
            switch_depth = depth
        elif text in "([":
            depth += 1
        elif text in ")]":
            depth -= 1
        elif text == "{":
            braces.append(switch_depth == depth)
            if switch_depth == depth:
                switch_depth = None
        elif text == "}":
            if braces:
                braces.pop()
        elif text == "case" and braces and braces[-1]:
            yield index


def case_findings(path, tokens, skipped_lines):
    """Reports multi-value cases that aren't one value per line, aligned.
    Adds the line of each later value to skipped_lines, for the indentation
    check to skip."""
    rule = "one_case_value_per_line"
    for index in switch_cases(tokens):
        _, line, column = tokens[index]
        values, end = split_list(tokens, index + 1, lambda word: word == ":")
        if end is None or len(values) < 2:
            continue
        first_column = values[0][0][2]
        for value in values[1:]:
            skipped_lines.add(value[0][1])
        own_lines = all(
            current[0][1] > previous[-1][1] for previous, current in zip(values, values[1:])
        )
        aligned = all(value[0][2] == first_column for value in values[1:])
        if not (own_lines and aligned):
            yield (
                f"{path}:{line}:{column}: error: A case with two or more values puts each "
                f"on its own line, aligned with the first ({rule})"
            )


def indentation_findings(path, source, skipped_lines):
    """SwiftLint's indentation_width algorithm, skipping skipped_lines."""
    rule = "indentation_width"
    previous = []  # The last valid line's indentation, then any failing lines' since.
    for number, line in enumerate(source.split("\n"), 1):
        stripped = line.lstrip(" \t")
        if not stripped or number in skipped_lines:
            continue
        width = len(line) - len(stripped)
        if "\t" in line[:width]:
            yield f"{path}:{number}:1: error: Indent with spaces, not tabs ({rule})"
            continue
        if not previous:
            previous = [width]
            if width:
                yield f"{path}:{number}:1: error: The first line isn't indented ({rule})"
            continue
        results = [
            width == last + INDENT or (last >= width and (last - width) % INDENT == 0)
            for last in previous
        ]
        if not any(results):
            yield (
                f"{path}:{number}:1: error: Indent by {INDENT} spaces more than the line "
                f"above, the same, or back to an earlier level ({rule})"
            )
        if results[0]:
            previous = [width]
        else:
            previous.append(width)


def findings(path):
    with open(path, encoding="utf-8") as f:
        source = f.read()
    tokenizer = Tokenizer(source)
    tokens = tokenizer.run()
    # Lines the indentation check skips: text in multi-line strings, and
    # (added by case_findings) aligned case values.
    skipped_lines = set(tokenizer.string_lines)
    yield from condition_findings(path, tokens)
    yield from case_findings(path, tokens, skipped_lines)
    yield from indentation_findings(path, source, skipped_lines)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    reported = [line for path in swift_files(sys.argv[1:]) for line in findings(path)]
    for line in reported:
        print(line)
    return 1 if reported else 0


if __name__ == "__main__":
    sys.exit(main())
```

### `tool/check_swift_previews.py`

Reports any `#Preview`, `PreviewProvider` or `PreviewModifier` outside an
`#if DEBUG` branch. SwiftLint's regex rules can't tell whether code is
inside an `#if`. Skip it if the project has no SwiftUI. Make it executable.

```python
#!/usr/bin/env python3
"""Checks that every SwiftUI preview is compiled into debug builds only.

Usage: check_swift_previews.py <folder or .swift file> [...]

Preview code goes inside `#if DEBUG`, which only the Debug build
configuration defines, so none of it ships in a release build. This reports
each `#Preview`, `PreviewProvider` and `PreviewModifier` that isn't inside
an `#if DEBUG` branch, in SwiftLint's format, so Xcode shows it inline.
Exits 1 if it reports anything.

Preview-only helpers (sample data, wrapper views) belong in the same
`#if DEBUG` block, but nothing marks them as preview code, so reviews
check those.
"""

import os
import re
import sys

# ADAPT: suffixes of generated Swift files to skip, such as ".pigeon.swift".
GENERATED_SUFFIXES = ()

RULE = "swiftui_previews_debug_only"
PREVIEW = re.compile(r"#Preview\b|\bPreviewProvider\b|\bPreviewModifier\b")
DIRECTIVE = re.compile(r"^\s*#(if|elseif|else|endif)\b(.*)$")


def swift_files(paths):
    for path in paths:
        if os.path.isfile(path):
            yield path
            continue
        for folder, _, names in os.walk(path):
            for name in sorted(names):
                if name.endswith(".swift") and not name.endswith(GENERATED_SUFFIXES):
                    yield os.path.join(folder, name)


def code_lines(source):
    """Yield (line number, line) with comments blanked out. Block comments
    are tracked across lines; string literals aren't parsed, which is fine
    for the names searched for."""
    in_block = False
    for number, line in enumerate(source.splitlines(), 1):
        code = []
        i = 0
        while i < len(line):
            if in_block:
                end = line.find("*/", i)
                if end == -1:
                    break
                in_block = False
                i = end + 2
            elif line.startswith("/*", i):
                in_block = True
                i += 2
            elif line.startswith("//", i):
                break
            else:
                code.append(line[i])
                i += 1
        yield number, "".join(code)


def findings(path):
    with open(path, encoding="utf-8") as f:
        source = f.read()
    # One entry per open #if: whether the branch being read is DEBUG.
    branches = []
    for number, line in code_lines(source):
        directive = DIRECTIVE.match(line)
        if directive:
            keyword, condition = directive[1], directive[2].strip()
            if keyword == "if":
                branches.append(condition == "DEBUG")
            elif keyword == "elseif" and branches:
                branches[-1] = condition == "DEBUG"
            elif keyword == "else" and branches:
                branches[-1] = False
            elif keyword == "endif" and branches:
                branches.pop()
            continue
        match = PREVIEW.search(line)
        if match and not any(branches):
            yield (
                f"{path}:{number}:{match.start() + 1}: error: SwiftUI preview code must be "
                f"inside #if DEBUG, so it never ships in a release build ({RULE})"
            )


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    reported = [line for path in swift_files(sys.argv[1:]) for line in findings(path)]
    for line in reported:
        print(line)
    return 1 if reported else 0


if __name__ == "__main__":
    sys.exit(main())
```

### `tool/lint_swift.sh`

Runs SwiftLint and both Python checks on the same folders, and fails on any
finding. It also fails if SwiftLint linted no files, since a config whose
paths match nothing would otherwise pass. Make it executable.

Pin one SwiftLint version for everyone (CI, every developer, Xcode). This
script uses `$SWIFTLINT` if set, else `swiftlint` on the `PATH`, and warns
when its version differs from the pinned one. A stricter setup downloads
the pinned release from GitHub and checks its SHA-256, so nothing depends
on what's installed.

```bash
#!/usr/bin/env bash
# Lints the hand-written Swift: SwiftLint with .swiftlint.yml, plus
# tool/check_swift_previews.py and tool/check_swift_layout.py, for what
# SwiftLint can't check. Fails on any finding, and if SwiftLint linted no
# files. CI, the Xcode build phase and tool/check_swift_lints.sh run it.

set -euo pipefail

cd "$(dirname "$0")/.."

# ADAPT: the folders .swiftlint.yml includes, for the Python checks.
swift_folders=(Sources/App Sources/Shared)

swiftlint_version=0.65.1

# Xcode build phases don't see Homebrew's PATH.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
swiftlint="${SWIFTLINT:-$(command -v swiftlint || true)}"
if [[ -z "$swiftlint" ]]; then
  echo "SwiftLint not found. Install SwiftLint $swiftlint_version, or set SWIFTLINT." >&2
  exit 1
fi
installed=$("$swiftlint" version)
if [[ "$installed" != "$swiftlint_version" ]]; then
  echo "warning: SwiftLint $installed found; these rules are tested with $swiftlint_version." >&2
fi

echo "==> SwiftLint $installed"
# Findings go to stdout; the "Done linting" summary goes to stderr.
set +e
output=$("$swiftlint" lint --strict --config .swiftlint.yml 2>&1)
status=$?
set -e
echo "$output" | grep -vE '^Linting |^Loading configuration' || true

echo '==> swiftui_previews_debug_only'
python3 tool/check_swift_previews.py "${swift_folders[@]}" || status=1

echo '==> one_condition_per_line, one_case_value_per_line, indentation_width'
python3 tool/check_swift_layout.py "${swift_folders[@]}" || status=1

if (( status != 0 )); then
  exit "$status"
fi

# Guards against a config that matches nothing: SwiftLint would pass.
files=$(sed -nE 's/^Done linting! .* in ([0-9]+) files?\.$/\1/p' <<<"$output")
if [[ -z "$files" || "$files" == 0 ]]; then
  echo "SwiftLint linted no files; check 'included' in .swiftlint.yml." >&2
  exit 1
fi
```

### Xcode build phase

In each app target, add a Run Script build phase named SwiftLint, before
Compile Sources:

```sh
# Lints the hand-written Swift with the same rules as CI (see
# tool/lint_swift.sh and .swiftlint.yml). Findings appear inline as errors
# and fail the build.
"$SRCROOT/../tool/lint_swift.sh"
```

- Untick "Based on dependency analysis", so it runs on every build.
- Set the target's `ENABLE_USER_SCRIPT_SANDBOXING` build setting to `NO`.
  The sandbox would otherwise stop the script reading the source files.
- Adjust `$SRCROOT/..` to wherever `tool/` sits relative to the Xcode
  project.

Because every finding is in `path:line:column: error: message (rule)`
form, Xcode shows each one inline at its line.

### `tool/check_swift_lints.sh` (the probe)

A lint that silently does nothing (a config whose paths match nothing, a
misspelled rule, a script that's no longer run) passes without checking
anything. This script writes a Swift file that breaks every rule, runs the
real lint, and fails unless the lint failed and every rule reported against
that file. When adding a rule, add a violation for it here. Make it
executable.

```bash
#!/usr/bin/env bash
# Proves the Swift lint is running, and that every rule it enforces reports
# and fails the lint. Writes a probe file that breaks every rule, runs
# tool/lint_swift.sh, checks that it failed and that each rule reported,
# and deletes the file. The rules come from .swiftlint.yml, plus the Python
# checks' rules, so a rule added there without a violation below fails this
# check.

set -euo pipefail

cd "$(dirname "$0")/.."

# ADAPT: a file inside one of the folders .swiftlint.yml includes.
probe=Sources/App/SwiftLintProbe.swift
if [[ -e "$probe" ]]; then
  echo "$probe already exists. Remove it and rerun." >&2
  exit 2
fi
trap 'rm -f "$probe"' EXIT

# One violation per rule. Add one here when adding a rule. Each function
# breaks only the rule it's named after.
cat > "$probe" <<'EOF'
// Written by tool/check_swift_lints.sh, which deletes it when it finishes.
import Foundation
import os
import SwiftUI

enum SwiftLintProbe { case a, b }

func probeForceUnwrapping(value: Int?) -> Int { value! }

func probeForceCast(value: Any) -> Int { value as! Int }

func probeThrows() throws -> Int { 1 }

func probeForceTry() -> Int { try! probeThrows() }

var probeImplicitlyUnwrapped: Int!

func probeNoAssertions() { fatalError("probe") }

func probeNoDirectLogging(logger: Logger) { logger.info("probe") }

func probeNoCatchAllCases(probe: SwiftLintProbe) -> Int {
    switch probe {
    case .a:
        return 1

    default:
        return 2
    }
}

// Indented 2 spaces instead of 4.
func probeIndentationWidth() -> Int {
  1
}

// No empty line after a closing brace.
func probeBlankLineAfterClosingBrace(value: Int) -> Int {
    if value > 0 {
        return value
    }
    return 0
}

// A case's body on the case's line.
func probeSwitchCaseOnNewline(probe: SwiftLintProbe) -> Int {
    switch probe {
    case .a: return 1

    case .b:
        return 2
    }
}

// No empty line between two cases.
func probeVerticalWhitespaceBetweenCases(probe: SwiftLintProbe) -> Int {
    switch probe {
    case .a:
        return 1
    case .b:
        return 2
    }
}

// Two values on one case line.
func probeOneCaseValuePerLine(probe: SwiftLintProbe) -> Int {
    switch probe {
    case .a, .b:
        return 1
    }
}

// A parameter with no argument label.
func probeNoUnnamedParameters(_ value: Int) -> Int {
    value
}

// Two conditions on one line.
func probeOneConditionPerLine(value: Int?) -> Int {
    guard let value, value > 0 else {
        return 0
    }

    return value
}

// Two parameters on one line.
func probeMultilineParameters(first: Int, second: Int) -> Int {
    first + second
}

// One parameter per line, but `(` and `)` share lines with them.
func probeMultilineParametersBrackets(first: Int,
    second: Int) -> Int {
    first + second
}

// Not inside #if DEBUG.
#Preview {
    Text("probe")
}
EOF

# The rules: SwiftLint's only_rules (other than the custom_rules entry) and
# custom rule names, plus the rules the Python checks report.
config_rules="$(awk '
  /^[a-z_]+:/ { section = $1; next }
  section == "only_rules:" && /^  - / { if ($2 != "custom_rules") print $2 }
  section == "custom_rules:" && /^  [a-z_]+:$/ { sub(/:$/, "", $1); print $1 }
' .swiftlint.yml)"
if [[ -z "$config_rules" ]]; then
  echo 'Found no rules in .swiftlint.yml.' >&2
  exit 1
fi
rules="$config_rules
swiftui_previews_debug_only
one_condition_per_line
one_case_value_per_line
indentation_width"

set +e
output=$(tool/lint_swift.sh 2>&1)
status=$?
set -e

probe_name=$(basename "$probe")
missing=()
for rule in $rules; do
  # The rule's name ends where the match does, so
  # multiline_parameters_brackets doesn't count for multiline_parameters.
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

If the project dropped `no_direct_logging` or has no SwiftUI, remove the
matching probe function (and the `os` or `SwiftUI` import), and drop
`swiftui_previews_debug_only` from the probe's rule list if the preview
check isn't used.

## Converting an existing codebase

Do the rules one at a time, building and running the lint after each, and
commit each separately so reviews can follow them.

- **Indentation, from 2 to 4 spaces:** if the code consistently uses
  multiples of 2, doubling each line's leading spaces is an exact reindent.
  Inside multi-line string literals, shift each line by the same amount as
  the string's closing `"""` instead, so the string's value doesn't change
  (JSON in a string must keep its own indent). Check afterwards that
  `git diff -w` shows nothing. Do this first: later rules assume 4 spaces.
- **One parameter per line:** run SwiftLint with only
  `multiline_parameters` (`allows_single_line: false`) to list the
  declarations, then split each parameter clause on commas outside
  brackets. Watch for commas inside types such as `(any Error)?` and
  `Dictionary<String, Int>`, and for the `->` arrow.
- **Argument labels:** remove `_` from your own declarations (not the
  framework-required ones), then let the compiler find the call sites:
  build, and for each `missing argument label 'x:' in call` error, insert
  the label at the error's column. The column sometimes points at the
  call's `(` instead of the argument, such as when the argument starts with
  `.` or sits on the next line, so insert after the `(` there. For a call
  with several unlabeled arguments the error names them all
  (`missing argument labels 'a:b:c:'`): label those by hand. Repeat until
  the build is clean, then search the diff for labels glued to a function
  name, such as `writePNGstyle: (`. Add the disable regions around the
  framework conformances last.
- **Case spacing:** SwiftLint fixes `vertical_whitespace_between_cases`
  itself with `swiftlint --fix` using a config with only that rule. Move
  one-line case bodies (`case .a: return 1`) below their `case` first, so
  the spacing rule sees every case.
- **Conditions, case values, empty lines after braces:** these are
  mechanical once the layout check or SwiftLint lists them. Rebuild each
  statement from the tokenizer's spans rather than with line-based regexes,
  and stop for a hand edit when a condition spans lines or has a comment
  inside.

After each step, run the lint script, the probe and the tests, and build
every app target.
