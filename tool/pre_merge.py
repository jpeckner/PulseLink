#!/usr/bin/env python3
# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""PulseLink's pre-merge checks, run as deterministically as possible.

The `pre-merge-checks` skill (`.claude/skills/pre-merge-checks/`) runs this.
It syncs the branch with its base, commits regenerated code and formatting,
runs every CI check, builds the release apps and checks them, runs the
Swift tests, checks the diff against the project's rules and the branch's
commits, keeps docs/apple-developer-setup.md and docs/google-play-setup.md
in step with the Xcode and Android projects, and keeps every check's result in a state file. What needs
judgment is a `review` row for Claude, or a `fail` with what to do; Claude
settles it, reruns what it touched with `--only`, and records reviews with
`resolve`. It never pushes, and merges only with `merge --confirmed`.

Usage:
  pre_merge.py run [--base <branch>] [--ai-model <name>] [--no-commits]
                   [--skip <phases>] [--only <phases>] [--logs <dir>]
      Runs the phases in order. --only reruns some phases and keeps the
      other rows from the last run on this branch. --ai-model names the
      model for the commits' trailer; it's required unless --no-commits.
  pre_merge.py resolve <row> <pass|fail|info|skipped> <note> [--logs <dir>]
      Records Claude's judgment on a row (a review, or a fail it overrides
      with a reason the report shows).
  pre_merge.py commit --type <type> --topic <topic> --ai-model <name>
                      [--milestone <N> | --no-milestone]
                      --bullet <text> [--bullet <text> ...] <path> [...]
      Commits exactly these paths with a .gitmessage-style message, for a
      fix Claude made during the checks. The subject names a milestone
      only if the branch's own commits do (or, with none yet, recent
      history does); --milestone and --no-milestone override that.
  pre_merge.py report [--logs <dir>]
      Prints the report from the state file.
  pre_merge.py merge --confirmed [--logs <dir>]
      Only when the user asked for the merge: merges a feature branch that
      the last report found ready into its base with --no-ff, and deletes
      it. Release and hotfix branches finish with tool/release.py.

Phases: sync, generated, unused, cocoapods, format, analyze, tests,
lint-plugin, native-lints, coverage, ci-steps, builds, swift-tests, rules,
hygiene, final.

Exit codes: 0 ready to merge, 1 not ready, 2 stopped for the user (or bad
usage), 3 rows still need Claude's review.
"""

from __future__ import annotations

import json
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import asdict, dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import release  # noqa: E402
from release import Failed, flutter_env, git, ref_exists  # noqa: E402

SKILL = Path(".claude/skills/pre-merge-checks")
PLAN = Path("BLE Heart-Rate Monitor Flutter + Apple Watch Build Plan.md")
PLUGIN = Path("tool/pulselink_lints")

PHASES = ["sync", "generated", "unused", "cocoapods", "format", "analyze", "tests", "lint-plugin",
          "native-lints", "coverage", "ci-steps", "builds", "swift-tests", "rules", "hygiene", "final"]

# The report's rows, in order, and the phase that fills each.
ROWS = [
    ("sync", "sync"),
    ("generated code", "generated"),
    ("orphaned generated files", "generated"),
    ("Apple Developer setup", "generated"),
    ("Google Play setup", "generated"),
    ("unused code", "unused"),
    ("dependencies", "unused"),
    ("CocoaPods", "cocoapods"),
    ("formatting", "format"),
    ("analyze", "analyze"),
    ("native lints", "native-lints"),
    ("tests", "tests"),
    ("Swift tests", "swift-tests"),
    ("lint plugin", "lint-plugin"),
    ("coverage of changes", "coverage"),
    ("CI steps", "ci-steps"),
    ("iOS release build", "builds"),
    ("Android release build", "builds"),
    ("debug code in release", "builds"),
    ("previews in release", "builds"),
    ("no assertions", "rules"),
    ("error handling", "rules"),
    ("rules in sync", "rules"),
    ("changelog", "rules"),
    ("release version", "sync"),
    ("secrets", "hygiene"),
    ("commit messages", "hygiene"),
    ("WIP commits", "hygiene"),
    ("leftovers", "hygiene"),
    ("large files", "hygiene"),
    ("final state", "final"),
]
ROW_NAMES = [name for name, _ in ROWS]
STATUSES = ("pass", "fixed", "fail", "info", "skipped", "review", "stop")
BLOCKING = ("fail", "stop", "review")

# The CI steps this script covers. A step not listed here is a review row,
# so a new CI step can't be silently skipped.
KNOWN_CI_STEPS = {
    "Install dependencies",
    "Check iOS uses Swift Package Manager only (no CocoaPods)",
    "Check generated code is up to date",
    "Check formatting",
    "Analyze (very_good_analysis and pulselink_lints)",
    "Check the lint plugin is running",
    "Test",
    "Lint native code (SwiftLint and detekt) and run Kotlin tests",
    "Check the native linters are running",
    "Check the lint plugin (format, analyze, test)",
    "Test the Python tools",
}

GENERATED = re.compile(
    r"(\.freezed\.dart|\.g\.dart|\.pigeon\.(dart|swift|kt)|(^|/)pubspec\.lock"
    r"|^lib/l10n/app_localizations[a-z_]*\.dart)$")
NATIVE = re.compile(r"^(ios|android)/")
# The milestone is optional: work outside a milestone leaves it out.
SUBJECT = re.compile(r"^(feat|fix|refactor|style|docs|test|chore)\(heart_rate_monitor\): (Milestone [0-9]+ - )?.+")
WIP = re.compile(r"\bwip\b|^(fixup|squash|amend)!|\b(tmp|temp|todo)\b", re.IGNORECASE)
SECRET = re.compile(r"(api[_-]?key|secret|token|password)\s*[:=]\s*[\"'][^\"']{8,}|BEGIN [A-Z ]*PRIVATE KEY",
                    re.IGNORECASE)
SECRET_FILE = re.compile(r"\.(jks|keystore|p12|p8|pem|mobileprovision)$|key\.properties$|google-services\.json$"
                         r"|GoogleService-Info\.plist$|\.env$")
LEFTOVER = re.compile(r"TODO|FIXME|XXX|HACK|\bprint\(|debugPrint\(|debugger\(|\bsolo: true|\bskip: (true|')")
ASSERTION = re.compile(r"\bassert\(|@Assert|\blate\b|throw (ArgumentError|StateError|RangeError|UnsupportedError"
                       r"|UnimplementedError|Exception)|[A-Za-z0-9_)\]]![.;,)\[ ]| as [A-Z]")
ERROR_HANDLING = re.compile(r"\basync\b|\bawait\b|\bFuture\b|\bStream\b|\bunawaited\(|\.listen\(|\bcatch\b"
                            r"|\bon [A-Z]\w*(Exception|Error)\b|\b(close|dispose|stop|cancel)\(")
# Paths whose feat and fix commits change what the app's user sees.
APP_CODE = re.compile(r"^(lib/|ios/(Runner|PulseLinkWatch|Shared)/|android/app/src/main/)")
DEBUG_ONLY = re.compile(r"(^|/)(debug_[^/]*\.dart|debug/)")
IOS_RACE = re.compile(r"input file '.*/Package\.swift' was modified during the build")
ISSUE = re.compile(r"^\s*(info|warning|error) [•-] ")
HUNK = re.compile(r"^@@ -\S+ \+(\d+)(?:,(\d+))? @@")


class Stop(Exception):
    """A step that needs the user: the run ends here."""


@dataclass
class Row:
    status: str
    detail: str
    lines: list[str] = field(default_factory=list)
    note: str = ""


@dataclass
class State:
    branch: str
    kind: str
    base: str
    start_head: str
    end_head: str = ""
    ai_model: str = ""
    no_commits: bool = False
    has_plugin: bool = False
    logs: str = ""
    rows: dict[str, Row] = field(default_factory=dict)
    stopped: str = ""

    def set(self, row: str, status: str, detail: str, lines: list[str] | None = None) -> None:
        self.rows[row] = Row(status, detail, lines or [])

    def save(self) -> None:
        data = asdict(self)
        (Path(self.logs) / "state.json").write_text(json.dumps(data, indent=2))

    @staticmethod
    def load(logs: Path) -> State | None:
        path = logs / "state.json"
        if not path.exists():
            return None
        data = json.loads(path.read_text())
        rows = {name: Row(**row) for name, row in data.pop("rows").items()}
        return State(**data, rows=rows)


def default_logs() -> Path:
    return Path(tempfile.gettempdir()) / "pulselink-pre-merge"


def run(state: State, name: str, command: list[str], cwd: str | None = None) -> tuple[int, str]:
    """Runs a command, logging to <logs>/<name>.log; returns (exit code, output)."""
    result = subprocess.run(command, capture_output=True, text=True, env=flutter_env(), cwd=cwd)
    output = result.stdout + result.stderr
    (Path(state.logs) / f"{name}.log").write_text(output)
    return result.returncode, output


def tail(text: str, count: int = 15) -> list[str]:
    return [line for line in text.splitlines() if line.strip()][-count:]


def commit_fix(state: State, kind: str, topic: str, bullets: list[str], paths: list[str]) -> str:
    return release.commit(paths, kind, topic, bullets, state.ai_model, release.milestone(state.base))


def branch_kind(branch: str, base_note: str | None) -> tuple[str, str]:
    match = re.match(r"^(release|hotfix)/", branch)
    if match:
        return match.group(1), release.KINDS[match.group(1)]
    return "feature", base_note or "develop"


def diff_added(state: State, *paths: str, unified: int = 0) -> list[tuple[str, int, str]]:
    """The lines the branch added, as (file, line number, text)."""
    text = git("diff", f"-U{unified}", f"{state.base}...HEAD", "--", *paths, check=False)
    added = []
    current = ""
    number = 0
    for line in text.splitlines():
        if line.startswith("+++ "):
            current = line[6:] if line.startswith("+++ b/") else ""
        elif (match := HUNK.match(line)):
            number = int(match.group(1))
        elif line.startswith("+") and current:
            added.append((current, number, line[1:]))
            number += 1
        elif line.startswith(" "):
            number += 1
    return added


# Phases ---------------------------------------------------------------------


def phase_sync(state: State) -> None:
    has_origin = "origin" in git("remote").splitlines()
    if state.kind in ("release", "hotfix"):
        if has_origin:
            result = subprocess.run(["git", "fetch", "-q", "origin", "main:main", "develop:develop"],
                                    capture_output=True, text=True)
            if result.returncode != 0:
                raise Stop("Fetching main and develop failed; a local copy may have diverged from "
                           f"origin. Tell the user, and reset neither: {result.stderr.strip()}")
        behind = len(release.missing_from_main())
        if behind:
            state.set("sync", "stop", f"main has {behind} commit(s) this branch doesn't")
            raise Stop("A hotfix reached main after this branch was cut. Ask the user whether to merge "
                       "main into it (`git merge --no-ff main`); never rebase a release or hotfix.")
        state.set("sync", "pass", "contains main; release and hotfix branches are never rebased")
        errors, _ = release.check_finish()
        state.set("release version", "fail" if errors else "pass",
                  f"{len(errors)} problem(s)" if errors else "version, build number and changelog entry ready",
                  errors)
        return

    state.set("release version", "skipped", "feature branch")
    if has_origin and ref_exists(f"refs/remotes/origin/{state.base}"):
        result = subprocess.run(["git", "fetch", "-q", "origin", f"{state.base}:{state.base}"],
                                capture_output=True, text=True)
        if result.returncode != 0:
            state.set("sync", "stop", f"local {state.base} has diverged from origin")
            raise Stop(f"`git fetch origin {state.base}:{state.base}` refused: the local {state.base} "
                       "has diverged from origin. Tell the user; don't reset either one.")
    behind = git("rev-list", "--count", f"HEAD..{state.base}")
    if behind == "0":
        state.set("sync", "pass", f"already contains {state.base}")
        return
    merges = git("rev-list", "--merges", f"{state.base}..HEAD")
    oldest = git("rev-list", f"{state.base}..HEAD").splitlines()
    pushed = git("branch", "-r", "--contains", oldest[-1], check=False) if has_origin and oldest else ""
    if merges or pushed:
        reason = "it has merge commits, which a rebase drops" if merges else f"{pushed.split()[0]} has its commits"
        state.set("sync", "stop", f"{behind} commit(s) behind {state.base}; not rebased: {reason}")
        raise Stop(f"The branch is behind {state.base} and can't be rebased safely ({reason}). "
                   "Ask the user whether to rebase or merge.")
    result = subprocess.run(["git", "rebase", "-q", state.base], capture_output=True, text=True)
    if result.returncode != 0:
        conflicts = git("diff", "--name-only", "--diff-filter=U", check=False).splitlines()
        git("rebase", "--abort", check=False)
        state.set("sync", "stop", "rebase conflicts; aborted", conflicts)
        raise Stop(f"Rebasing onto {state.base} conflicts in {', '.join(conflicts) or 'some files'}; the "
                   "rebase was aborted, so nothing changed. Ask the user whether to resolve the "
                   "conflicts (regenerate a conflicting .freezed.dart from its source) or leave it.")
    state.set("sync", "fixed", f"rebased onto {state.base}, which had {behind} new commit(s)")


def orphaned_generated() -> list[str]:
    orphans = []
    for path in git("ls-files", "*.freezed.dart", "*.g.dart").splitlines():
        source = Path(re.sub(r"\.(freezed|g)\.dart$", ".dart", path))
        part = f"part '{Path(path).name}';"
        if not source.exists() or part not in source.read_text():
            orphans.append(path)
    contracts = "".join(p.read_text() for p in sorted(Path("pigeons").glob("*.dart")))
    for path in git("ls-files", "*.pigeon.dart", "*.pigeon.swift", "*.pigeon.kt").splitlines():
        if f"'{path}'" not in contracts:
            orphans.append(path)
    return orphans


def discard(paths: list[str]) -> None:
    tracked = set(git("ls-files", "--", *paths).splitlines()) if paths else set()
    if tracked:
        git("restore", "--staged", "--worktree", "--", *sorted(tracked))
    for path in paths:
        if path not in tracked and Path(path).exists():
            Path(path).unlink()


def phase_generated(state: State) -> None:
    generated_code(state)
    apple_developer_setup(state)
    google_play_setup(state)


def apple_developer_setup(state: State) -> None:
    """The Apple Developer account's App IDs, capabilities and profiles."""
    store_checklist(state, "Apple Developer setup", "tool/apple_developer_setup.py",
                    "docs/apple-developer-setup.md", "Apple IDs")


def google_play_setup(state: State) -> None:
    """Play Console's package names, signing, permission declarations and
    Data safety basis."""
    store_checklist(state, "Google Play setup", "tool/google_play_setup.py", "docs/google-play-setup.md",
                    "Play docs")


def store_checklist(state: State, row: str, tool: str, path: str, topic: str) -> None:
    """Regenerates a store account checklist from the project and commits it
    if it changed: what the account needs is otherwise found only when
    signing or an upload fails."""
    if not Path(tool).exists():
        state.set(row, "skipped", f"no {tool} on this branch")
        return
    code, output = run(state, Path(tool).stem, ["python3", tool])
    problems = [line for line in output.splitlines() if line.startswith(("problem:", "error:"))]
    changed = path in release.changed_paths()
    if changed and state.no_commits:
        discard([path])
        state.set(row, "fail", f"{path} is out of date (not committed: --no-commits)", problems)
        return
    if changed:
        commit_fix(state, "docs", topic, [f"Regenerate {path} from the project."], [path])
    if code != 0:
        state.set(row, "fail", f"the project needs a fix before the checklist is right: see {tool}'s problems",
                  problems or tail(output))
    elif changed:
        state.set(row, "fixed", f"committed the updated {path}: tell the user what to change in the account",
                  git("show", "--stat", "--format=", "HEAD").splitlines())
    else:
        state.set(row, "pass", "up to date")


def generated_code(state: State) -> None:
    code, output = run(state, "regenerate", ["tool/regenerate.sh"])
    if code != 0:
        state.set("generated code", "stop", "tool/regenerate.sh failed", tail(output))
        raise Stop("tool/regenerate.sh failed; see the end of its log.")
    changed = release.changed_paths()
    native = [p for p in changed if NATIVE.match(p) and not GENERATED.search(p)]
    other = [p for p in changed if not GENERATED.search(p) and not NATIVE.match(p)]
    if native:
        state.set("generated code", "stop", "regenerating changed native project files",
                  git("diff", "--stat", "--", *native).splitlines())
        raise Stop("Regenerating changed files under ios/ or android/ (Flutter rewrites them after an "
                   "upgrade or a plugin change). Show the user `git diff --stat` and ask whether to "
                   "commit them.")
    if other:
        state.set("generated code", "stop", "regenerating changed unexpected files", other)
        raise Stop("Regenerating changed files that aren't generated output: " + ", ".join(other))
    generated = [p for p in changed if GENERATED.search(p)]
    orphans = orphaned_generated()

    if state.no_commits:
        discard(generated)
        state.set("generated code", "fail" if generated else "pass",
                  f"{len(generated)} file(s) out of date (not committed: --no-commits)" if generated
                  else "up to date", generated)
        state.set("orphaned generated files", "fail" if orphans else "pass",
                  f"{len(orphans)} orphan(s) (not deleted: --no-commits)" if orphans else "none", orphans)
        return
    for path in orphans:
        git("rm", "-q", "--", path)
    if generated or orphans:
        bullets = []
        if generated:
            bullets.append("Regenerate " + ", ".join(generated) + ", which were out of date.")
        if orphans:
            bullets.append("Delete " + ", ".join(orphans) + ", left behind by a removed source.")
        commit_fix(state, "chore", "generated", bullets, generated + orphans)
    state.set("generated code", "fixed" if generated else "pass",
              f"committed {len(generated)} regenerated file(s)" if generated else "up to date", generated)
    state.set("orphaned generated files", "fixed" if orphans else "pass",
              f"deleted {len(orphans)}" if orphans else "none", orphans)


def phase_unused(state: State) -> None:
    tool_dir = SKILL / "find_unused_code"
    code, output = run(state, "unused-pub-get", ["dart", "pub", "get"], cwd=str(tool_dir))
    if code == 0:
        code, output = run(state, "unused", ["dart", "run", "bin/find_unused_code.dart", os.getcwd()],
                           cwd=str(tool_dir))
    if code != 0:
        state.set("unused code", "fail", "find_unused_code failed", tail(output))
    else:
        unused, tests_only, group = [], [], None
        for line in output.splitlines():
            if line.startswith("== Unused:"):
                group = unused
            elif line.startswith("== Used only by tests:"):
                group = tests_only
            elif group is not None and line.strip():
                group.append(line.strip())
        lines = list(unused)
        if unused:
            files = sorted({entry.split(":", 1)[0] for entry in unused})
            candidates = git("log", "--branches", "--not", "HEAD", "--format=%h %s", "--", *files,
                             check=False).splitlines()
            if candidates:
                lines.append("Commits on other local branches that touch these files:")
                for candidate in candidates:
                    sha = candidate.split()[0]
                    branches = ", ".join(b.strip("* ") for b in
                                         git("branch", "--contains", sha).splitlines())
                    lines.append(f"  {candidate} (on {branches})")
        if tests_only:
            lines.append("Used only by tests (informational):")
            lines += [f"  {entry}" for entry in tests_only]
        lines.append("Unused public members aren't checked, only top-level declarations.")
        state.set("unused code", "fail" if unused else "pass",
                  (f"{len(unused)} unused: delete each, or keep it with `// unused-code: keep, <reason>`, "
                   "commit, and rerun --only generated,unused,analyze,tests") if unused
                  else f"nothing unused; {len(tests_only)} used only by tests", lines)

    code, output = run(state, "dependencies", ["python3", str(SKILL / "check_dependencies.py")])
    state.set("dependencies", "info", "every dependency is used" if code == 0 else "see the list",
              [] if code == 0 else tail(output, 30))


def phase_cocoapods(state: State) -> None:
    exists = Path("ios/Podfile").exists()
    state.set("CocoaPods", "fail" if exists else "pass",
              "ios/Podfile exists; this project uses Swift Package Manager only (not deleted)"
              if exists else "no Podfile")


def phase_format(state: State) -> None:
    command = ["dart", "format", "--output=none", "--set-exit-if-changed", "lib", "test"]
    code, output = run(state, "format", command)
    files = [line.split(" ", 1)[1] for line in output.splitlines() if line.startswith("Changed ")]
    if code == 0:
        state.set("formatting", "pass", "formatted")
    elif state.no_commits or not files:
        state.set("formatting", "fail", f"{len(files)} file(s) need `dart format`", files or tail(output))
    else:
        run(state, "format-fix", ["dart", "format", "lib", "test"])
        commit_fix(state, "style", "formatting", ["Run dart format on " + ", ".join(files) + "."], files)
        state.set("formatting", "fixed", f"formatted and committed {len(files)} file(s)", files)


def phase_analyze(state: State) -> None:
    command = ["flutter", "analyze", "--fatal-infos", "--fatal-warnings"]
    code, output = run(state, "analyze", command)
    plugin_lines: list[str] = []
    plugin_ok = True
    if state.has_plugin and Path("tool/check_lint_plugin.sh").exists():
        probe, probe_output = run(state, "check-lint-plugin", ["tool/check_lint_plugin.sh"])
        plugin_ok = probe == 0
        plugin_lines = [line for line in probe_output.splitlines() if not line.startswith("OK:")]
        if plugin_ok and "Rebuilding" in probe_output:
            # The first analyze ran with a stale copy of the plugin.
            code, output = run(state, "analyze", command)
            plugin_lines.append("The plugin's cached copy was stale; analyze ran again.")
    elif state.has_plugin:
        state.set("analyze", "review", "no tool/check_lint_plugin.sh: check by hand that the plugin reports")
        return
    issues = [line.strip() for line in output.splitlines() if ISSUE.match(line)]
    if code == 0 and plugin_ok:
        state.set("analyze", "pass", "no issues; every lint plugin rule reports" if state.has_plugin
                  else "no issues", plugin_lines)
    else:
        detail = f"{len(issues)} issue(s)" if code != 0 else "the lint plugin isn't reporting"
        state.set("analyze", "fail", detail, issues + (plugin_lines if not plugin_ok else []))


TEST_FILE = re.compile(r"((?:[^\s:]*/)?test/\S+_test\.dart)")
SEED = re.compile(r"--test-randomize-ordering-seed[= ](\d+)")
TOTALS = re.compile(r"\+(\d+)(?: ~(\d+))?(?: -(\d+))?: (All tests passed|Some tests failed)")


def phase_tests(state: State) -> None:
    code, output = run(state, "test", ["flutter", "test", "--coverage", "--test-randomize-ordering-seed", "random"])
    seed = (SEED.search(output) or [None, "?"])[1]
    totals = TOTALS.findall(output)
    passed, skipped, failed = (totals[-1][:3] if totals else ("?", "", ""))
    summary = f"{passed} passed" + (f", {skipped} skipped" if skipped else "") + \
              (f", {failed} failed" if failed else "") + f"; seed {seed}"
    if code == 0:
        state.set("tests", "pass", summary)
        return
    root = os.getcwd() + "/"
    errors = [line.strip() for line in output.splitlines() if line.rstrip().endswith("[E]")]
    files = sorted({m.group(1).replace(root, "") for line in errors if (m := TEST_FILE.search(line))})
    lines = list(errors)
    for path in files:
        same, _ = run(state, f"test-rerun-{Path(path).stem}",
                      ["flutter", "test", path, "--test-randomize-ordering-seed", seed])
        others = [run(state, f"test-random-{Path(path).stem}-{i}",
                      ["flutter", "test", path, "--test-randomize-ordering-seed", "random"])[0] for i in range(5)]
        if same == 0:
            kind = "flaky (passed when rerun with the same seed)"
        elif all(other != 0 for other in others):
            kind = "consistent (failed every rerun)"
        else:
            kind = f"order-dependent (fails with seed {seed}, passed {others.count(0)} of 5 random orders)"
        lines.append(f"{path}: {kind}")
    state.set("tests", "fail", summary or "failed", lines or tail(output))


def phase_lint_plugin(state: State) -> None:
    lines, failed = [], False
    if state.has_plugin:
        for name, command in (
            ("plugin-format", ["dart", "format", "--output=none", "--set-exit-if-changed", "lib", "test"]),
            ("plugin-analyze", ["dart", "analyze", "--fatal-infos", "--fatal-warnings"]),
            ("plugin-test", ["dart", "test", "--test-randomize-ordering-seed", "random"]),
        ):
            code, output = run(state, name, command, cwd=str(PLUGIN))
            lines.append(f"{' '.join(command[:2])}: {'passed' if code == 0 else 'FAILED'}")
            if code != 0:
                failed = True
                lines += tail(output, 10)
    if git("diff", "--name-only", f"{state.base}...HEAD", "--", str(SKILL / "find_unused_code"), check=False):
        code, output = run(state, "unused-test", ["dart", "test"], cwd=str(SKILL / "find_unused_code"))
        lines.append(f"find_unused_code's tests: {'passed' if code == 0 else 'FAILED'}")
        failed |= code != 0
    code, output = run(state, "python-tests", ["python3", "-m", "unittest", "discover", "-s", "tool",
                                                "-p", "*_test.py"])
    ran = re.search(r"Ran (\d+) test", output)
    lines.append(f"Python tool tests: {ran.group(1) if ran else '?'} ran, {'passed' if code == 0 else 'FAILED'}")
    if code != 0:
        failed = True
        lines += [line for line in output.splitlines() if line.startswith(("FAIL:", "ERROR:"))]
    state.set("lint plugin", "fail" if failed else "pass",
              "with the Python tool tests" + ("" if state.has_plugin else "; no lint plugin on this branch"),
              lines)


def phase_native_lints(state: State) -> None:
    if not Path("tool/lint_native.sh").exists():
        state.set("native lints", "skipped", "no tool/lint_native.sh on this branch")
        return
    code, output = run(state, "lint-native", ["tool/lint_native.sh"])
    probe, probe_output = run(state, "check-native-lints", ["tool/check_native_lints.sh"])
    kotlin = re.search(r"Kotlin unit tests: (\d+) ran", output)
    detail = f"Kotlin unit tests: {kotlin.group(1) if kotlin else '?'} ran"
    lines = []
    if code != 0:
        lines += ["tool/lint_native.sh:"] + tail(output, 25)
    if probe != 0:
        lines += ["tool/check_native_lints.sh:"] + tail(probe_output, 15)
    state.set("native lints", "pass" if code == probe == 0 else "fail", detail, lines)


def phase_coverage(state: State) -> None:
    if not Path("coverage/lcov.info").exists():
        state.set("coverage of changes", "skipped", "no coverage/lcov.info; run the tests phase")
        return
    _, output = run(state, "coverage", ["python3", str(SKILL / "changed_line_coverage.py"),
                                        "coverage/lcov.info", state.base])
    summary = next((line[3:] for line in output.splitlines() if line.startswith("== Changed executable")), "")
    lines = [line for line in output.splitlines() if line and not line.startswith("==")]
    state.set("coverage of changes", "info", summary or "see the log", lines)


def phase_ci_steps(state: State) -> None:
    workflow = Path(".github/workflows/ci.yml")
    if not workflow.exists():
        state.set("CI steps", "skipped", "no CI workflow")
        return
    names = re.findall(r"^\s*- name: (.+?)\s*$", workflow.read_text(), re.MULTILINE)
    unknown = [name for name in names if name not in KNOWN_CI_STEPS]
    state.set("CI steps", "review" if unknown else "pass",
              "CI has steps this script doesn't run: run them, then add them to pre_merge.py" if unknown
              else f"all {len(names)} CI steps covered", unknown)


def android_sdk() -> Path | None:
    for candidate in (os.environ.get("ANDROID_HOME"), os.environ.get("ANDROID_SDK_ROOT"),
                      str(Path.home() / "Library/Android/sdk")):
        if candidate and Path(candidate).is_dir():
            return Path(candidate)
    return None


def first_error(output: str) -> list[str]:
    errors = [line.strip() for line in output.splitlines() if re.search(r"\berror\b|FAILURE|What went wrong", line,
                                                                        re.IGNORECASE)]
    return errors[:5] or tail(output, 10)


def phase_builds(state: State) -> None:
    ios_app = Path("build/ios/iphoneos/Runner.app")
    apk = Path("build/app/outputs/flutter-apk/app-release.apk")
    built_ios = built_android = False
    if platform.system() == "Darwin" and shutil.which("xcodebuild"):
        command = ["flutter", "build", "ios", "--release", "--no-codesign", "-v"]
        code, output = run(state, "build-ios", command)
        retried = False
        if code != 0 and IOS_RACE.search(output):
            # `flutter build ios` rewrites the generated plugin package's
            # Package.swift twice while xcodebuild is already reading build
            # settings (once from the template, then to raise its iOS
            # version), and now and then Xcode fails within seconds with
            # this message. That's Flutter's tooling, not the app: the same
            # build passes when rerun. It happened most after the Swift
            # tests, which is why they run after the builds. Retry once, and
            # only for this message.
            retried = True
            code, output = run(state, "build-ios-retry", command)
        built_ios = code == 0
        state.set("iOS release build", "pass" if built_ios else "fail",
                  ("passed" if built_ios else "failed") + (" after one retry for Flutter's Package.swift race"
                                                           if retried else ""),
                  [] if built_ios else first_error(output))
    else:
        state.set("iOS release build", "skipped", "no Xcode on this computer")

    if android_sdk():
        code, output = run(state, "build-android", ["flutter", "build", "apk", "--release"])
        built_android = code == 0
        state.set("Android release build", "pass" if built_android else "fail",
                  "passed" if built_android else "failed", [] if built_android else first_error(output))
    else:
        state.set("Android release build", "skipped", "no Android SDK found")

    binaries = ([str(ios_app / "Frameworks/App.framework/App")] if built_ios else []) + \
               ([str(apk)] if built_android else [])
    if binaries:
        code, output = run(state, "check-release-binary",
                           ["python3", str(SKILL / "check_release_binary.py"), *binaries])
        state.set("debug code in release", "pass" if code == 0 else "fail",
                  tail(output, 1)[0] if code == 0 else "debug-only code is in a release build: find the import "
                  "that pulls it in outside main()'s kReleaseMode branch", [] if code == 0 else tail(output))
    else:
        state.set("debug code in release", "skipped", "no release build")
    if built_ios:
        code, output = run(state, "check-release-previews",
                           ["python3", str(SKILL / "check_release_previews.py"), str(ios_app / "Runner"),
                            str(ios_app / "Watch/PulseLinkWatch.app/PulseLinkWatch")])
        state.set("previews in release", "pass" if code == 0 else "fail",
                  "none in the iOS or watch app" if code == 0 else "SwiftUI preview code outside #if DEBUG, or demo code outside #if DEMO_DATA",
                  [] if code == 0 else tail(output))
    else:
        state.set("previews in release", "skipped", "no iOS build")

    if state.kind in ("release", "hotfix"):
        version_errors = built_versions(built_ios, built_android, ios_app, apk)
        row = state.rows.get("release version", Row("pass", ""))
        if version_errors:
            state.set("release version", "fail", "the built apps don't carry pubspec.yaml's version",
                      row.lines + version_errors)


def built_versions(built_ios: bool, built_android: bool, ios_app: Path, apk: Path) -> list[str]:
    current = release.pubspec_version()
    if current is None:
        return ["pubspec.yaml has no valid version."]
    name, build = str(current[0]), str(current[1])
    errors = []
    if built_ios:
        found = subprocess.run(["/usr/libexec/PlistBuddy", "-c", "Print CFBundleShortVersionString",
                                "-c", "Print CFBundleVersion", str(ios_app / "Info.plist")],
                               capture_output=True, text=True).stdout.split()
        if found != [name, build]:
            errors.append(f"The iOS app is {' '.join(found) or '?'}, not {name} {build}.")
    sdk = android_sdk()
    tools = sorted((sdk / "build-tools").glob("*/aapt2")) if sdk else []
    if built_android and tools:
        badging = subprocess.run([str(tools[-1]), "dump", "badging", str(apk)], capture_output=True,
                                 text=True).stdout
        code = re.search(r"versionCode='(\d+)'", badging)
        version = re.search(r"versionName='([^']+)'", badging)
        if not code or not version or (version.group(1), code.group(1)) != (name, build):
            errors.append(f"The APK is {version.group(1) if version else '?'} ({code.group(1) if code else '?'}), "
                          f"not {name} ({build}).")
    return errors


def phase_swift_tests(state: State) -> None:
    if not Path("tool/test_swift.sh").exists() or platform.system() != "Darwin":
        state.set("Swift tests", "skipped", "no tool/test_swift.sh or no Xcode")
        return
    code, output = run(state, "test-swift", ["tool/test_swift.sh"])
    if "simulator is available" in output:
        state.set("Swift tests", "skipped", tail(output, 1)[0])
        return
    total = re.search(r"^(\d+) tests passed\.$", output, re.MULTILINE)
    failures = [line.strip() for line in output.splitlines() if re.search(r"Test case '.*' failed", line)]
    state.set("Swift tests", "pass" if code == 0 else "fail",
              f"{total.group(1)} passed" if total else "failed", failures or ([] if code == 0 else tail(output)))


def section(text: str, heading: str) -> str:
    match = re.search(rf"^## {re.escape(heading)}\n(.*?)(?=^## |\Z)", text, re.MULTILINE | re.DOTALL)
    return match.group(1) if match else ""


def has_reason(path: str, number: int) -> bool:
    """Whether an ignore at path:number has a comment saying why: text after
    the rule names, or a // comment (not another ignore) on the line above."""
    lines = Path(path).read_text().splitlines() if Path(path).exists() else []
    if number < 1 or number > len(lines):
        return False
    line = lines[number - 1]
    after = re.split(r"ignore:\s*[\w, ]*no_assertions[\w, ]*", line, maxsplit=1)
    if len(after) == 2 and re.search(r"\w{3,}", after[1]):
        return True
    above = lines[number - 2].strip() if number >= 2 else ""
    return above.startswith("//") and "ignore" not in above and len(above.split()) >= 4


def phase_rules(state: State) -> None:
    dart = ["lib/*.dart", ":!*.freezed.dart", ":!*.g.dart", ":!*.pigeon.dart"]
    # No assertions.
    options = Path("analysis_options.yaml")
    if options.exists() and re.search(r"^\s*no_assertions:\s*true", options.read_text(), re.MULTILINE):
        ignores = [(f, n, t) for f, n, t in diff_added(state, *dart)
                   if re.search(r"ignore(_for_file)?:.*no_assertions", t)]
        bad = [f"{f}:{n}: {t.strip()}" for f, n, t in ignores if "ignore_for_file" in t or not has_reason(f, n)]
        state.set("no assertions", "fail" if bad else "pass",
                  f"{len(bad)} ignore(s) without a reason, or ignore_for_file" if bad else
                  f"analyze enforces it; {len(ignores)} ignore(s) added, each with a reason",
                  bad or [f"{f}:{n}" for f, n, _ in ignores])
    else:
        hits = [f"{f}:{n}: {t.strip()}" for f, n, t in diff_added(state, *dart)
                if ASSERTION.search(t) and not re.match(r"\s*(//|import )", t)]
        state.set("no assertions", "review" if hits else "pass",
                  "possible assertions: read each in context" if hits else "none added", hits)

    # Error handling.
    added = diff_added(state, *dart)
    triggers = sorted({f for f, _, t in added if ERROR_HANDLING.search(t)} |
                      {f for f, _, _ in added if f.startswith("lib/data/")})
    state.set("error handling", "review" if triggers else "pass",
              f"run the error-handling-review skill on {state.base}...HEAD" if triggers else
              "the diff adds no async calls, cleanup, catches, subscriptions or data-layer code", triggers)

    # Rules kept in sync.
    changed = set(git("diff", "--name-only", f"{state.base}...HEAD", "--", "CLAUDE.md", str(PLAN)).splitlines())
    base_plan = git("show", f"{state.base}:{PLAN}", check=False)
    plan_rules_changed = PLAN.exists() and section(base_plan, "Instructions for Claude") != \
        section(PLAN.read_text(), "Instructions for Claude")
    claude_changed = "CLAUDE.md" in changed
    if claude_changed and plan_rules_changed:
        state.set("rules in sync", "review", "both changed: check they say the same thing")
    elif claude_changed or plan_rules_changed:
        state.set("rules in sync", "fail",
                  ("CLAUDE.md changed but the plan's Instructions for Claude didn't" if claude_changed
                   else "the plan's Instructions for Claude changed but CLAUDE.md didn't"))
    else:
        state.set("rules in sync", "pass", "neither changed")

    # Changelog.
    if state.kind != "feature":
        state.set("changelog", "skipped", "release and hotfix branches: see release version")
    elif not Path("CHANGELOG.md").exists():
        state.set("changelog", "skipped", "no CHANGELOG.md")
    else:
        added_entry, _ = release.changelog_check(state.base)
        commits = [line for line in git("log", "--no-merges", "--format=%h %s", f"{state.base}..HEAD").splitlines()
                   if release.COMMIT_TYPE.match(line.split(" ", 1)[-1])]
        app_facing = []
        for line in commits:
            sha = line.split()[0]
            files = git("diff-tree", "--no-commit-id", "--name-only", "-r", sha).splitlines()
            if any(APP_CODE.match(f) and not DEBUG_ONLY.search(f) and "Tests/" not in f for f in files):
                app_facing.append(line)
        if added_entry:
            state.set("changelog", "pass", "the branch added to [Unreleased]")
        elif app_facing:
            state.set("changelog", "fail",
                      "feat or fix commits change app code but [Unreleased] has no new entry: add one for "
                      "the user, or resolve with the reason the user can't see the change", app_facing)
        else:
            state.set("changelog", "pass",
                      "no feat or fix commits" if not commits else "its feat and fix commits change no app code",
                      commits)


def phase_hygiene(state: State) -> None:
    span = f"{state.base}..HEAD"
    full = git("diff", f"{state.base}...HEAD", check=False)
    secret_lines = [line[:120] for line in full.splitlines() if line.startswith("+") and SECRET.search(line)]
    added_files = git("diff", "--name-only", "--diff-filter=A", f"{state.base}...HEAD").splitlines()
    secret_files = [f for f in added_files if SECRET_FILE.search(f)]
    if secret_lines or secret_files:
        shas = git("log", "--format=%h %s", span, "--", *secret_files, check=False).splitlines() if secret_files else []
        state.set("secrets", "fail", "possible secrets: tell the user which commits; removing them rewrites "
                  "history, their decision, and a pushed secret must be rotated", secret_lines + secret_files + shas)
    else:
        state.set("secrets", "pass", "none")

    problems = []
    log = git("log", "--format=%h%x00%B%x01", span)
    for entry in filter(None, (e.strip("\n") for e in log.split("\x01"))):
        sha, _, body = entry.partition("\x00")
        lines = body.splitlines()
        subject = lines[0] if lines else ""
        if subject.startswith("Merge "):
            continue
        if not SUBJECT.match(subject):
            problems.append(f"{sha}: subject doesn't match <type>(heart_rate_monitor): [Milestone N - ]<topic>")
        if len(subject) > 50:
            problems.append(f"{sha}: subject is {len(subject)} characters (limit 50)")
        if len(lines) > 1 and lines[1].strip():
            problems.append(f"{sha}: line 2 isn't blank")
        long = [i + 1 for i, line in enumerate(lines[2:], start=2) if len(line) > 72]
        if long:
            problems.append(f"{sha}: line(s) {', '.join(map(str, long))} longer than 72")
        if "Co-Authored-By" in body:
            problems.append(f"{sha}: has a Co-Authored-By line, which this repo's commits don't use")
    count = len(git("rev-list", "--no-merges", span).splitlines())
    state.set("commit messages", "fail" if problems else "pass",
              f"{len(problems)} problem(s); don't reword them, report" if problems else f"{count} commit(s) checked",
              problems)

    wip = [line for line in git("log", "--format=%h %s", span).splitlines()
           if WIP.search(line.split(" ", 1)[-1])]
    state.set("WIP commits", "fail" if wip else "pass", "for the user to squash or keep" if wip else "none", wip)

    leftovers = [f"{f}:{n}: {t.strip()}" for f, n, t in
                 diff_added(state, "*.dart", ":!*.freezed.dart", ":!*.g.dart", ":!*.pigeon.dart")
                 if LEFTOVER.search(t)]
    state.set("leftovers", "fail" if leftovers else "pass",
              "TODOs, prints, solo or skip: some may be intended; report, don't remove" if leftovers else "none",
              leftovers)

    large = []
    for path in git("diff", "--name-only", "--diff-filter=AM", f"{state.base}...HEAD").splitlines():
        if Path(path).is_file() and Path(path).stat().st_size > 1_000_000:
            large.append(f"{path}: {Path(path).stat().st_size:,} bytes")
    state.set("large files", "fail" if large else "pass", "over 1 MB" if large else "none", large)


def phase_final(state: State) -> None:
    left = release.changed_paths()
    state.set("final state", "fail" if left else "pass",
              "files left modified or untracked: should a fix's commit have had them?" if left else "clean", left)


PHASE_FUNCTIONS = {
    "sync": phase_sync, "generated": phase_generated, "unused": phase_unused, "cocoapods": phase_cocoapods,
    "format": phase_format, "analyze": phase_analyze, "tests": phase_tests, "lint-plugin": phase_lint_plugin,
    "native-lints": phase_native_lints, "coverage": phase_coverage, "ci-steps": phase_ci_steps,
    "builds": phase_builds, "swift-tests": phase_swift_tests, "rules": phase_rules, "hygiene": phase_hygiene,
    "final": phase_final,
}


# Report ---------------------------------------------------------------------


def verdict(state: State) -> tuple[int, str]:
    if state.stopped:
        return 2, f"**stopped**: {state.stopped}"
    missing = [name for name in ROW_NAMES if name not in state.rows]
    failing = [name for name, row in state.rows.items() if row.status in ("fail", "stop")]
    reviews = [name for name, row in state.rows.items() if row.status == "review"]
    if failing:
        return 1, "**not ready**: " + ", ".join(failing) + " failed"
    if reviews:
        return 3, "**not ready yet**: " + ", ".join(reviews) + " need Claude's review"
    if missing:
        return 1, "**not ready**: not run: " + ", ".join(missing)
    return 0, "**ready to merge**"


def report(state: State) -> tuple[int, str]:
    code, line = verdict(state)
    out = [line, "", f"Branch `{state.branch}` ({state.kind}), base `{state.base}`, "
           f"starting HEAD `{state.start_head[:7]}`. Logs: {state.logs}", "",
           "| Check | Status | Detail |", "|---|---|---|"]
    for name in ROW_NAMES:
        row = state.rows.get(name)
        if row is None:
            out.append(f"| {name} | not run | |")
            continue
        detail = row.detail.replace("|", "\\|")
        if row.note:
            detail += f" (Claude: {row.note.replace('|', '/')})"
        out.append(f"| {name} | {row.status} | {detail} |")
    made = git("log", "--format=%h %s", f"{state.start_head}..HEAD", check=False)
    out += ["", "Commits this run made:", made or "(none)"]
    for name in ROW_NAMES:
        row = state.rows.get(name)
        if row and row.lines and row.status in ("fail", "stop", "review", "info", "fixed"):
            out += ["", f"**{name}** ({row.status}):"] + [f"    {line}" for line in row.lines[:60]]
            if len(row.lines) > 60:
                out.append(f"    ... and {len(row.lines) - 60} more; see the logs")
    out += ["", f"To undo this run's commits: `git reset --hard {state.start_head[:7]}`.",
            "If you'd like a review before merging, run `/code-review`."]
    return code, "\n".join(out)


# Commands -------------------------------------------------------------------


def option(args: list[str], name: str) -> str | None:
    if name in args:
        i = args.index(name)
        if i + 1 < len(args):
            value = args[i + 1]
            del args[i:i + 2]
            return value
        raise Failed(f"{name} needs a value.")
    return None


def flag(args: list[str], name: str) -> bool:
    if name in args:
        args.remove(name)
        return True
    return False


def phase_list(text: str | None) -> list[str]:
    if not text:
        return []
    names = [name.strip() for name in text.split(",") if name.strip()]
    unknown = [name for name in names if name not in PHASES]
    if unknown:
        raise Failed(f"Unknown phase(s): {', '.join(unknown)}. Phases: {', '.join(PHASES)}.")
    return names


def command_run(args: list[str], logs: Path) -> int:
    base_note = option(args, "--base")
    ai_model = option(args, "--ai-model") or ""
    skip = phase_list(option(args, "--skip"))
    only = phase_list(option(args, "--only"))
    no_commits = flag(args, "--no-commits")
    if args:
        raise Failed(f"Unexpected arguments: {' '.join(args)}")
    if not no_commits and not ai_model.strip():
        raise Failed("--ai-model <name> is required unless --no-commits, for the commits' trailer.")

    branch = git("branch", "--show-current")
    if branch in ("develop", "main", ""):
        print(f"error: on {branch or 'a detached HEAD'}; run the checks on a feature, release or hotfix branch.")
        return 2
    if release.changed_paths():
        print("error: the working tree isn't clean; ask the user about their changes first:")
        print("\n".join(f"  {path}" for path in release.changed_paths()))
        return 2
    kind, base = branch_kind(branch, base_note)
    if not ref_exists(base):
        print(f"error: the base branch {base} doesn't exist.")
        return 2

    logs.mkdir(parents=True, exist_ok=True)
    previous = State.load(logs) if only else None
    if only and (previous is None or previous.branch != branch):
        print("error: --only needs a full run on this branch first.")
        return 2
    head = git("rev-parse", "HEAD")
    state = previous or State(branch=branch, kind=kind, base=base, start_head=head)
    state.ai_model = ai_model or state.ai_model
    state.no_commits = no_commits
    state.logs = str(logs)
    state.stopped = ""
    state.has_plugin = bool(git("ls-files", str(PLUGIN / "pubspec.yaml"), check=False))
    for name in skip:
        for row, phase in ROWS:
            if phase == name:
                state.set(row, "skipped", "skipped by the user's notes")
    phases = [p for p in (only or PHASES) if p not in skip]
    if only and "final" not in phases:
        phases.append("final")
    for name in phases:
        print(f"==> {name}", flush=True)
        try:
            PHASE_FUNCTIONS[name](state)
        except Stop as stop:
            state.stopped = str(stop)
            break
        finally:
            state.save()
    state.end_head = git("rev-parse", "HEAD")
    state.save()
    code, text = report(state)
    print("")
    print(text)
    return code


def command_resolve(args: list[str], logs: Path) -> int:
    if len(args) != 3 or args[0] not in ROW_NAMES or args[1] not in ("pass", "fail", "info", "skipped"):
        raise Failed(f"resolve <row> <pass|fail|info|skipped> <note>; rows: {', '.join(ROW_NAMES)}")
    state = State.load(logs)
    if state is None or args[0] not in state.rows:
        raise Failed(f"No result for {args[0]} to resolve; run the checks first.")
    if not args[2].strip():
        raise Failed("The note can't be empty: it's the reason the report shows.")
    row = state.rows[args[0]]
    row.status, row.note = args[1], args[2].strip()
    state.save()
    print(f"{args[0]}: {row.status} ({row.note})")
    return 0


def command_commit(args: list[str]) -> int:
    kind = option(args, "--type")
    topic = option(args, "--topic")
    ai_model = option(args, "--ai-model") or ""
    milestone_number = option(args, "--milestone")
    no_milestone = flag(args, "--no-milestone")
    if milestone_number is not None and (no_milestone or not milestone_number.isdigit()):
        raise Failed("--milestone takes a number, and can't go with --no-milestone.")
    bullets = []
    while (bullet := option(args, "--bullet")) is not None:
        bullets.append(bullet)
    if not kind or not topic or not bullets or not args:
        raise Failed("commit needs --type, --topic, --ai-model, at least one --bullet and the paths.")
    if kind not in ("feat", "fix", "refactor", "style", "docs", "test", "chore"):
        raise Failed(f"{kind} isn't one of feat, fix, refactor, style, docs, test, chore.")
    missing = [path for path in args if not Path(path).exists() and not git("ls-files", path)]
    if missing:
        raise Failed("No such paths: " + ", ".join(missing))
    if milestone_number is None and not no_milestone:
        milestone_number = release.milestone(branch_kind(git("branch", "--show-current"), None)[1])
    sha = release.commit(args, kind, topic, bullets, ai_model, milestone_number)
    print(f"Committed {sha}: {git('log', '-1', '--format=%s')}")
    return 0


def command_merge(args: list[str], logs: Path) -> int:
    if not flag(args, "--confirmed") or args:
        raise Failed("merge --confirmed, only when the user asked for the merge.")
    state = State.load(logs)
    if state is None:
        raise Failed("No checks have run; run them first.")
    if state.kind != "feature":
        raise Failed("Release and hotfix branches finish with `tool/release.py finish-merge`.")
    code, line = verdict(state)
    if code != 0:
        print(f"error: the last report wasn't ready: {line}")
        return 1
    branch = git("branch", "--show-current")
    if branch != state.branch or git("rev-parse", "HEAD") != state.end_head or release.changed_paths():
        print("error: the branch changed since the checks ran; run them again.")
        return 1
    git("switch", "-q", state.base)
    result = subprocess.run(["git", "merge", "--no-ff", "--no-edit", branch], capture_output=True, text=True)
    if result.returncode != 0:
        git("merge", "--abort", check=False)
        git("switch", "-q", branch)
        print(f"error: the merge failed and was aborted: {result.stdout}{result.stderr}")
        return 1
    git("branch", "-d", branch)
    print(f"Merged {branch} into {state.base} as {git('rev-parse', '--short', 'HEAD')}, and deleted it.")
    ahead = git("rev-list", "--count", f"origin/{state.base}..{state.base}", check=False)
    if ahead:
        print(f"{state.base} is {ahead} commit(s) ahead of origin. Nothing was pushed.")
    return 0


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    os.chdir(git("rev-parse", "--show-toplevel"))
    command, args = argv[0], list(argv[1:])
    try:
        logs = Path(option(args, "--logs") or default_logs())
        if command == "run":
            return command_run(args, logs)
        if command == "resolve":
            return command_resolve(args, logs)
        if command == "commit":
            return command_commit(args)
        if command == "report" and not args:
            state = State.load(logs)
            if state is None:
                raise Failed("No checks have run; run them first.")
            code, text = report(state)
            print(text)
            return code
        if command == "merge":
            return command_merge(args, logs)
    except Failed as failure:
        print(f"error: {failure}")
        return 2
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
