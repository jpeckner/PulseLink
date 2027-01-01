#!/usr/bin/env python3
# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""The mechanical half of the error-handling review.

The `error-handling-review` skill (`.claude/skills/error-handling-review/`)
runs this first, then reviews what it lists that needs judgment. The rule
is "Error handling" in CLAUDE.md.

Usage:
  error_handling_scan.py [--base <branch>] [<range> | <path> ...]
      With no range or paths: everything the branch changed since it left
      the base (default develop), uncommitted and untracked files included.
      A range (A...B or A..B) scans that diff; paths scan whole files or
      folders.

It prints:
  == Files to read in full     the changed files (generated ones skipped)
  == Findings                  rule breaks on changed lines: fix each
  == To check                  changed lines that need judgment
  == Tests                     cleanup and typed results without tests

Exit codes: 0 no findings, 1 findings, 2 bad usage.
"""

from __future__ import annotations

import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

GENERATED = re.compile(r"\.(freezed|g|pigeon)\.(dart|swift|kt)$")
SCANNED = ("lib/", "test/", "pigeons/", "ios/", "android/")
HUNK = re.compile(r"^@@ -\S+ \+(\d+)(?:,(\d+))? @@")
CATCH = re.compile(r"\bcatch\s*\(")
# `on Type` starts a line or follows the try block's `}`; `extension on Type`
# doesn't count.
ON_TYPE = re.compile(r"(?:^\s*|\}\s*)on\s+([A-Z][\w<>?, ]*?)\s*(catch\b|\{)")
ERROR_TYPES = re.compile(r"(?:^\s*|\}\s*)on\s+(Error|TypeError|StateError|ArgumentError|RangeError|AssertionError"
                         r"|NoSuchMethodError|UnsupportedError|UnimplementedError|Object|dynamic)\b")
THROW_CAUGHT = re.compile(r"\bthrow\s+(e|error|err|ex|exception)\s*;")
DIRECT_LOG = re.compile(r"\bdeveloper\.log\(|(?<![\w.])print\(|\bdebugPrint\(")
NEW_TRACKER = re.compile(r"\bTrackerService\(")
OPTIONAL_TRACKER = re.compile(r"\bTrackerService\?")
DISCARD = re.compile(r"^\s*final _ = ")
IGNORE = re.compile(r"ignore(?:_for_file)?:\s*([\w, ]*(?:no_ignored_results|no_catch_all_cases"
                    r"|use_switch_on_closed_types)[\w, ]*)")
CLEANUP = re.compile(r"^\s*(?:@override\s+)?(?:Future<void>|FutureOr<void>|void)\s+(close|dispose|stop|cancel)"
                     r"\(\)\s*(?:async\s*)?\{")
SEALED = re.compile(r"^\s*sealed class (\w+)")
CLASS = re.compile(r"^\s*(?:abstract |base |final |sealed |interface )*class (\w+)")
DEBUG_ONLY = re.compile(r"(^|/)(debug_[^/]*\.dart|debug/)")


@dataclass(frozen=True)
class Item:
    path: str
    line: int
    rule: str
    message: str

    def __str__(self) -> str:
        return f"{self.path}:{self.line} [{self.rule}] {self.message}"


def git(*args: str) -> str:
    result = subprocess.run(["git", *args], capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit(f"error: git {' '.join(args)} failed: {result.stderr.strip()}")
    return result.stdout


def changed_lines(diff: str) -> dict[str, set[int]]:
    files: dict[str, set[int]] = {}
    current = None
    for line in diff.splitlines():
        if line.startswith("+++ "):
            current = line[6:] if line.startswith("+++ b/") else None
            if current:
                files.setdefault(current, set())
        elif current and (match := HUNK.match(line)):
            start, count = int(match.group(1)), int(match.group(2) or "1")
            files[current].update(range(start, start + count))
    return files


def scope(args: list[str], base: str) -> dict[str, set[int] | None]:
    """Each file to scan, with its changed lines (None: every line)."""
    files: dict[str, set[int] | None] = {}
    if args and re.search(r"\.\.", args[0]):
        files.update(changed_lines(git("diff", "-U0", args[0], "--", *SCANNED)))
    elif args:
        for arg in args:
            path = Path(arg)
            for file in ([path] if path.is_file() else sorted(p for p in path.rglob("*") if p.is_file())):
                files[str(file)] = None
    else:
        merge_base = git("merge-base", base, "HEAD").strip()
        files.update(changed_lines(git("diff", "-U0", merge_base, "--", *SCANNED)))
        for path in git("ls-files", "--others", "--exclude-standard", "--", *SCANNED).splitlines():
            files[path] = None
    return {path: lines for path, lines in sorted(files.items())
            if not GENERATED.search(path) and Path(path).is_file()}


def block_end(lines: list[str], start: int, column: int = 0) -> int:
    """The index of the line that closes the first brace opened at or after
    lines[start][column]."""
    depth = 0
    opened = False
    for i in range(start, len(lines)):
        for char in lines[i][column if i == start else 0:]:
            if char == "{":
                depth += 1
                opened = True
            elif char == "}":
                depth -= 1
            if opened and depth == 0:
                return i
    return len(lines) - 1


def has_comment_above(lines: list[str], index: int) -> bool:
    if "//" in lines[index]:
        return True
    above = lines[index - 1].strip() if index > 0 else ""
    return above.startswith("//") and not above.startswith("// ignore")


def has_reason(line: str, above: str, rules: str) -> bool:
    after = line.split(rules, 1)[-1]
    if re.search(r"\w{3,}", after):
        return True
    return above.startswith("//") and "ignore" not in above and len(above.split()) >= 4


def statement(lines: list[str], index: int) -> str:
    """The text from lines[index] to the end of its statement."""
    text = ""
    depth = 0
    for line in lines[index:index + 25]:
        text += line + "\n"
        depth += line.count("(") - line.count(")")
        if depth <= 0 and line.rstrip().endswith((";", ",", ")")):
            break
    return text


def scan_dart(path: str, changed: set[int] | None) -> tuple[list[Item], list[Item]]:
    findings: list[Item] = []
    checks: list[Item] = []
    lines = Path(path).read_text().splitlines()
    in_lib = path.startswith("lib/")

    def touched(first: int, last: int) -> bool:
        return changed is None or any(n in changed for n in range(first + 1, last + 2))

    for i, line in enumerate(lines):
        if not touched(i, i):
            continue
        code = line.split("//", 1)[0]
        if in_lib:
            if CATCH.search(code) and not ON_TYPE.search(code):
                findings.append(Item(path, i + 1, "specific-catch", "catch without `on SomeType`"))
            if ERROR_TYPES.search(code):
                findings.append(Item(path, i + 1, "specific-catch",
                                     "catches an Error (a programmer error), or everything"))
            if THROW_CAUGHT.search(code):
                findings.append(Item(path, i + 1, "rethrow", "use `rethrow`, which keeps the stack trace"))
            if DIRECT_LOG.search(code) and not DEBUG_ONLY.search(path) and not path.endswith("tracker_service.dart"):
                findings.append(Item(path, i + 1, "tracker", "log through TrackerService, not print or developer.log"))
            if NEW_TRACKER.search(code) and path not in ("lib/main.dart", "lib/data/tracker_service.dart"):
                findings.append(Item(path, i + 1, "tracker", "only main() creates a TrackerService; take it as a "
                                     "required constructor argument"))
            if OPTIONAL_TRACKER.search(code):
                findings.append(Item(path, i + 1, "tracker", "TrackerService must be a required, non-null argument"))
            if DISCARD.search(line) and not has_comment_above(lines, i):
                findings.append(Item(path, i + 1, "discard", "`final _ =` needs a comment saying why"))
            if (match := IGNORE.search(line)):
                above = lines[i - 1].strip() if i > 0 else ""
                if "ignore_for_file" in line or not has_reason(line, above, match.group(1)):
                    findings.append(Item(path, i + 1, "ignore", f"ignore of {match.group(1).strip()} without a "
                                         "reason, or for the whole file"))
            if ".listen(" in code and "onError" not in statement(lines, i) and not has_comment_above(lines, i):
                checks.append(Item(path, i + 1, "listen", "no onError: can this stream emit errors? If so, handle "
                                   "them, or comment where they go"))
            if "unawaited(" in code and not has_comment_above(lines, i):
                checks.append(Item(path, i + 1, "unawaited", "can this Future fail? If so, comment what happens"))
            if (on := ON_TYPE.search(code)) and "{" in code[on.start(1):]:
                end = block_end(lines, i, on.start(1))
                body = [ln.strip() for ln in lines[i + 1:end] if ln.strip() and not ln.strip().startswith("//")]
                if not body:
                    findings.append(Item(path, i + 1, "swallowed", "the catch block does nothing: return a result, "
                                         "report it, or rethrow"))
                elif not re.search(r"\b(return|rethrow|throw|logError|logInfo|emit|add|complete|completeError)\b",
                                   " ".join(body)):
                    checks.append(Item(path, i + 1, "catch", "is the error turned into a result, reported or "
                                       "rethrown?"))

    for i, line in enumerate(lines):
        match = CLEANUP.match(line) if in_lib else None
        if not match:
            continue
        end = block_end(lines, i)
        if not touched(i, end):
            continue
        body = "\n".join(lines[i + 1:end])
        name = match.group(1)
        super_call = re.search(rf"super\.{name}\(\)", body)
        before = body[:super_call.start()] if super_call else ""
        if super_call and "finally" not in before and re.search(r"\bawait\b", before):
            findings.append(Item(path, i + 1, "cleanup", f"super.{name}() runs after awaited calls, which can "
                                 "throw, but isn't in a finally"))
        checks.append(Item(path, i + 1, "cleanup", f"{name}(): read it: can't-throw steps first, every must-run "
                           "step in a finally, Futures awaited together, the error still reaching the caller"))
    return findings, checks


def test_text() -> str:
    return "\n".join(p.read_text() for p in sorted(Path("test").rglob("*.dart")) if p.is_file())


def scan_tests(files: dict[str, set[int] | None]) -> list[Item]:
    items: list[Item] = []
    tests = test_text() if Path("test").is_dir() else ""
    for path in files:
        if not path.startswith("lib/") or not path.endswith(".dart") or DEBUG_ONLY.search(path):
            continue
        lines = Path(path).read_text().splitlines()
        classes = [(i, m.group(1)) for i, line in enumerate(lines) if (m := CLASS.match(line))]
        for i, line in enumerate(lines):
            if CLEANUP.match(line) and "await" in "\n".join(lines[i:block_end(lines, i) + 1]):
                # Async cleanup waits on dependencies, which can fail.
                owner = next((name for j, name in reversed(classes) if j < i), None)
                failing = owner and re.search(rf"\b{owner}\b[\s\S]{{0,4000}}?(Failing\w+|thenThrow|throwsA)|"
                                              rf"(Failing\w+|thenThrow|throwsA)[\s\S]{{0,4000}}?\b{owner}\b", tests)
                if owner and not failing:
                    items.append(Item(path, i + 1, "failure-test", f"no test of {owner} with a failing dependency "
                                      "found: every cleanup path needs one"))
        for i, line in enumerate(lines):
            sealed = SEALED.match(line)
            if not sealed:
                continue
            cases = re.findall(rf"class (\w+)[^{{]*\b(?:extends|implements) {sealed.group(1)}\b", "\n".join(lines))
            for case in cases:
                if not re.search(rf"\b{case}\b", tests):
                    items.append(Item(path, i + 1, "case-test", f"no test mentions {case}, a case of "
                                      f"{sealed.group(1)}"))
    return items


def main(argv: list[str]) -> int:
    args = list(argv)
    base = "develop"
    if "--base" in args:
        i = args.index("--base")
        if i + 1 >= len(args):
            print(__doc__)
            return 2
        base = args[i + 1]
        del args[i:i + 2]
    if any(arg.startswith("-") for arg in args):
        print(__doc__)
        return 2
    files = scope(args, base)
    findings: list[Item] = []
    checks: list[Item] = []
    native = []
    for path, changed in files.items():
        if path.endswith(".dart") and not path.startswith("pigeons/"):
            found, check = scan_dart(path, changed)
            findings += found
            checks += check
        elif path.startswith(("ios/", "android/")) and path.endswith((".swift", ".kt")):
            native.append(path)
    tests = scan_tests(files)

    print(f"== Files to read in full ({len(files)})")
    for path in files:
        print(f"  {path}")
    if native:
        print("  (native files: check them against the same rule, with ErrorTracker in place of TrackerService)")
    print(f"== Findings ({len(findings)})")
    for item in findings:
        print(f"  {item}")
    print(f"== To check ({len(checks)})")
    for item in checks:
        print(f"  {item}")
    print(f"== Tests ({len(tests)})")
    for item in tests:
        print(f"  {item}")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
