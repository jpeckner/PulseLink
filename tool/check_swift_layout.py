#!/usr/bin/env python3
# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""Checks the Swift layout rules that SwiftLint can't.

Usage: check_swift_layout.py <folder or .swift file> [...]

Three of CLAUDE.md's "Swift formatting" rules:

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

This reports each finding in SwiftLint's format, so Xcode shows it inline,
and exits 1 if it reports anything.

SwiftLint's regex rules can't tell a condition's comma, or a case value's,
from one inside a call such as `f(a, b)`, and its indentation_width rule
has no way to allow aligned case values, hence this script. It reads
Swift as tokens, skipping comments and string literals (including raw and
multi-line ones), and splits lists on commas outside brackets.
tool/lint_native.sh runs it with SwiftLint, on the same folders, and
tool/check_native_lints.sh proves each rule reports. Pigeon's generated
`*.pigeon.swift` files are skipped.
"""

import os
import sys

OPENING = {"(": ")", "[": "]", "{": "}"}
INDENT = 4


def swift_files(paths):
    for path in paths:
        if os.path.isfile(path):
            yield path
            continue
        for folder, _, names in os.walk(path):
            for name in sorted(names):
                if name.endswith(".swift") and not name.endswith(".pigeon.swift"):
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
