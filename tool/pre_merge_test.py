# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""Tests for pre_merge.py's checks that need only git, each in a throwaway
repository. The phases that run Flutter, Xcode or Gradle are exercised by
the skill's own runs, not here.

Run from the repo root: python3 -m unittest discover -s tool -p '*_test.py'
"""

from __future__ import annotations

import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pre_merge  # noqa: E402
from release_test import GIT_ENV, Repo  # noqa: E402
import apple_developer_setup_test as apple  # noqa: E402
import google_play_setup_test as play  # noqa: E402

GOOD = "feat(heart_rate_monitor): Milestone 8 - "


class PreMergeTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.logs_temp = tempfile.TemporaryDirectory()
        self.repo = Repo(Path(self.temp.name))
        self.cwd = os.getcwd()
        self.env = dict(os.environ)
        os.environ.update(GIT_ENV)
        os.chdir(self.repo.root)
        self.repo.git("switch", "-q", "-c", "feat/Thing")
        self.logs = Path(self.logs_temp.name)

    def tearDown(self):
        os.chdir(self.cwd)
        os.environ.clear()
        os.environ.update(self.env)
        self.temp.cleanup()
        self.logs_temp.cleanup()

    def state(self, branch: str = "feat/Thing", kind: str = "feature", base: str = "develop") -> pre_merge.State:
        return pre_merge.State(branch=branch, kind=kind, base=base, start_head=self.repo.git("rev-parse", "HEAD"),
                               logs=str(self.logs), ai_model="Claude Test")

    def add(self, path: str, text: str, message: str) -> None:
        full = self.repo.root / path
        full.parent.mkdir(parents=True, exist_ok=True)
        full.write_text(text)
        self.repo.commit(message)

    # Hygiene ----------------------------------------------------------------

    def test_commit_messages(self):
        self.add("a.txt", "a", GOOD + "fine")
        self.add("b.txt", "b", "wip stuff")
        self.add("c.txt", "c", GOOD + "x\n\n- " + "y" * 80 + "\n\nCo-Authored-By: Someone")
        state = self.state()
        pre_merge.phase_hygiene(state)
        problems = "\n".join(state.rows["commit messages"].lines)
        self.assertEqual(state.rows["commit messages"].status, "fail")
        self.assertIn("subject doesn't match", problems)
        self.assertIn("longer than 72", problems)
        self.assertIn("Co-Authored-By", problems)
        self.assertEqual(state.rows["WIP commits"].status, "fail")
        self.assertEqual(len(state.rows["WIP commits"].lines), 1)

    def test_commit_messages_without_a_milestone(self):
        self.add("a.txt", "a", "refactor(heart_rate_monitor): source")
        state = self.state()
        pre_merge.phase_hygiene(state)
        self.assertEqual(state.rows["commit messages"].status, "pass", state.rows["commit messages"].lines)

    def commit_command(self, *extra: str) -> str:
        """Commits a new file with pre_merge.py commit, and returns its subject."""
        self.repo.write(f"file{len(self.repo.git('log', '--format=%h').splitlines())}.txt", "x")
        path = self.repo.git("ls-files", "--others", "--exclude-standard")
        code = pre_merge.command_commit(["--type", "fix", "--topic", "thing", "--ai-model", "Claude Test",
                                         "--bullet", "Fix it.", *extra, path])
        self.assertEqual(code, 0)
        return self.repo.git("log", "-1", "--format=%s")

    def test_commit_follows_the_branch_on_the_milestone(self):
        # No commits of its own yet: recent history names Milestone 1.
        self.assertEqual(self.commit_command(), "fix(heart_rate_monitor): Milestone 1 - thing")
        self.repo.git("switch", "-q", "develop")
        self.repo.git("switch", "-q", "-c", "feat/Other")
        self.add("o.txt", "o", "refactor(heart_rate_monitor): other")
        # Its own commits leave the milestone out, so this one does too.
        self.assertEqual(self.commit_command(), "fix(heart_rate_monitor): thing")
        self.assertEqual(self.commit_command("--milestone", "9"),
                         "fix(heart_rate_monitor): Milestone 9 - thing")
        self.repo.git("switch", "-q", "feat/Thing")
        self.assertEqual(self.commit_command("--no-milestone"), "fix(heart_rate_monitor): thing")
        with self.assertRaises(pre_merge.Failed):
            pre_merge.command_commit(["--type", "fix", "--topic", "t", "--ai-model", "C", "--bullet", "b",
                                      "--milestone", "9", "--no-milestone", "x"])

    def test_clean_hygiene(self):
        self.add("lib/a.dart", "void a() {}\n", GOOD + "fine")
        state = self.state()
        pre_merge.phase_hygiene(state)
        for row in ("secrets", "commit messages", "WIP commits", "leftovers", "large files"):
            self.assertEqual(state.rows[row].status, "pass", row)

    def test_leftovers_secrets_and_large_files(self):
        self.add("lib/a.dart", "void a() {\n  print('x');\n}\n", GOOD + "a")
        # Split, so this file's own line doesn't look like a secret.
        self.add("config.dart", "const apiKey" + " = 'abcdefghijklmnop';\n", GOOD + "b")
        self.add("key.properties", "x", GOOD + "c")
        self.add("big.bin", "x" * 1_000_001, GOOD + "d")
        state = self.state()
        pre_merge.phase_hygiene(state)
        self.assertEqual(state.rows["leftovers"].lines, ["lib/a.dart:2: print('x');"])
        self.assertEqual(state.rows["secrets"].status, "fail")
        self.assertIn("key.properties", state.rows["secrets"].lines)
        self.assertIn("big.bin", state.rows["large files"].lines[0])

    # Rules ------------------------------------------------------------------

    def test_assertion_ignores_need_a_reason(self):
        self.add("analysis_options.yaml", "plugins:\n  rules:\n      no_assertions: true\n", GOOD + "opts")
        self.add("lib/a.dart",
                 "// The platform guarantees this value is set before use.\n"
                 "// ignore: no_assertions\nfinal a = b!;\n"
                 "// ignore: no_assertions\nfinal c = d!;\n", GOOD + "a")
        state = self.state()
        pre_merge.phase_rules(state)
        row = state.rows["no assertions"]
        self.assertEqual(row.status, "fail")
        self.assertEqual(row.lines, ["lib/a.dart:4: // ignore: no_assertions"])

    def test_error_handling_and_rules_in_sync(self):
        self.add("lib/data/source.dart", "Future<void> f() async {}\n", GOOD + "a")
        self.add("CLAUDE.md", "rules\n", GOOD + "b")
        state = self.state()
        pre_merge.phase_rules(state)
        self.assertEqual(state.rows["error handling"].status, "review")
        self.assertEqual(state.rows["error handling"].lines, ["lib/data/source.dart"])
        self.assertEqual(state.rows["rules in sync"].status, "fail")

    def test_changelog(self):
        self.add("tool/x.py", "x", "feat(heart_rate_monitor): Milestone 8 - tool")
        state = self.state()
        pre_merge.phase_rules(state)
        self.assertEqual(state.rows["changelog"].status, "pass")
        self.assertIn("change no app code", state.rows["changelog"].detail)

        self.add("lib/debug/demo.dart", "x", "feat(heart_rate_monitor): Milestone 8 - demo")
        pre_merge.phase_rules(state)
        self.assertEqual(state.rows["changelog"].status, "pass")

        self.add("lib/screen.dart", "x", "feat(heart_rate_monitor): Milestone 8 - screen")
        pre_merge.phase_rules(state)
        self.assertEqual(state.rows["changelog"].status, "fail")
        self.assertEqual(len(state.rows["changelog"].lines), 1)

        text = self.repo.read("CHANGELOG.md").replace("- A thing.", "- A thing.\n- A screen.")
        self.add("CHANGELOG.md", text, "docs(heart_rate_monitor): Milestone 8 - changelog")
        pre_merge.phase_rules(state)
        self.assertEqual(state.rows["changelog"].status, "pass")

    # Sync -------------------------------------------------------------------

    def test_sync_rebases_a_feature_branch(self):
        self.add("a.txt", "a", GOOD + "a")
        self.repo.git("switch", "-q", "develop")
        self.add("b.txt", "b", GOOD + "b")
        self.repo.git("switch", "-q", "feat/Thing")
        state = self.state()
        pre_merge.phase_sync(state)
        self.assertEqual(state.rows["sync"].status, "fixed")
        self.assertEqual(self.repo.git("rev-list", "--count", "HEAD..develop"), "0")

    def test_sync_stops_on_conflicts_and_aborts(self):
        self.add("a.txt", "branch", GOOD + "a")
        self.repo.git("switch", "-q", "develop")
        self.add("a.txt", "develop", GOOD + "b")
        self.repo.git("switch", "-q", "feat/Thing")
        state = self.state()
        with self.assertRaises(pre_merge.Stop):
            pre_merge.phase_sync(state)
        self.assertEqual(state.rows["sync"].lines, ["a.txt"])
        self.assertEqual(self.repo.git("status", "--porcelain"), "")
        self.assertEqual(self.repo.git("branch", "--show-current"), "feat/Thing")

    def test_sync_stops_a_release_missing_main(self):
        self.repo.git("switch", "-q", "-c", "release/1.0.0", "develop")
        self.repo.git("switch", "-q", "main")
        self.add("hotfix.txt", "x", GOOD + "hotfix")
        self.repo.git("switch", "-q", "release/1.0.0")
        state = self.state("release/1.0.0", "release", "develop")
        with self.assertRaises(pre_merge.Stop):
            pre_merge.phase_sync(state)
        self.assertEqual(state.rows["sync"].status, "stop")

    # Generated --------------------------------------------------------------

    def test_orphaned_generated_files(self):
        Path("pigeons").mkdir()
        self.add("pigeons/api.dart", "dartOut: 'lib/api.pigeon.dart',\n", GOOD + "pigeon")
        self.add("lib/a.dart", "part 'a.freezed.dart';\n", GOOD + "a")
        self.add("lib/a.freezed.dart", "x", GOOD + "a gen")
        self.add("lib/gone.freezed.dart", "x", GOOD + "orphan")
        self.add("lib/api.pigeon.dart", "x", GOOD + "api")
        self.add("lib/old.pigeon.dart", "x", GOOD + "old")
        self.assertEqual(sorted(pre_merge.orphaned_generated()), ["lib/gone.freezed.dart", "lib/old.pigeon.dart"])

    def add_apple_project(self, export: str = apple.EXPORT) -> None:
        tool = Path(__file__).resolve().parent / "apple_developer_setup.py"
        self.add("tool/apple_developer_setup.py", tool.read_text(), GOOD + "tool")
        self.add("ios/Runner.xcodeproj/project.pbxproj", apple.PROJECT, GOOD + "project")
        self.add("ios/App/App.entitlements", apple.ENTITLEMENTS, GOOD + "entitlements")
        self.add("ios/App/Info.plist", apple.INFO, GOOD + "info")
        self.add("ios/ExportOptions-Release.plist", export, GOOD + "export")
        self.add("docs/apple-developer-setup.md", "# Setup\n<!-- BEGIN GENERATED by "
                 "tool/apple_developer_setup.py: don't edit by hand -->\n<!-- END GENERATED -->\n", GOOD + "doc")

    def test_apple_developer_setup_is_regenerated_and_committed(self):
        self.add_apple_project()
        state = self.state()

        pre_merge.apple_developer_setup(state)

        self.assertEqual(state.rows["Apple Developer setup"].status, "fixed")
        self.assertIn("com.example.app.watchkitapp", self.repo.read("docs/apple-developer-setup.md"))
        self.assertEqual(self.repo.git("status", "--porcelain"), "")
        self.assertIn("Apple IDs", self.repo.git("log", "-1", "--format=%s"))

        again = self.state()
        pre_merge.apple_developer_setup(again)
        self.assertEqual(again.rows["Apple Developer setup"].status, "pass")

    def test_apple_developer_setup_fails_on_a_project_problem(self):
        self.add_apple_project(apple.EXPORT.replace(
            "<key>com.example.app.watchkitapp</key><string>Watch Profile</string>", ""))
        state = self.state()

        pre_merge.apple_developer_setup(state)

        row = state.rows["Apple Developer setup"]
        self.assertEqual(row.status, "fail")
        self.assertTrue(any("com.example.app.watchkitapp" in line for line in row.lines))

    def test_apple_developer_setup_without_commits_changes_nothing(self):
        self.add_apple_project()
        state = self.state()
        state.no_commits = True

        pre_merge.apple_developer_setup(state)

        self.assertEqual(state.rows["Apple Developer setup"].status, "fail")
        self.assertEqual(self.repo.git("status", "--porcelain"), "")

    def test_apple_developer_setup_is_skipped_without_the_tool(self):
        state = self.state()

        pre_merge.apple_developer_setup(state)

        self.assertEqual(state.rows["Apple Developer setup"].status, "skipped")

    def test_google_play_setup_is_regenerated_and_committed(self):
        tool = Path(__file__).resolve().parent / "google_play_setup.py"
        self.add("tool/google_play_setup.py", tool.read_text(), GOOD + "tool")
        self.add("android/app/build.gradle.kts", play.GRADLE, GOOD + "gradle")
        self.add("android/app/src/main/AndroidManifest.xml", play.MAIN, GOOD + "manifest")
        self.add("docs/google-play-setup.md", "<!-- BEGIN GENERATED by tool/google_play_setup.py: don't edit "
                 "by hand -->\n<!-- END GENERATED -->\n", GOOD + "doc")
        state = self.state()

        pre_merge.google_play_setup(state)

        self.assertEqual(state.rows["Google Play setup"].status, "fixed")
        self.assertIn("com.example.app.profile", self.repo.read("docs/google-play-setup.md"))
        self.assertIn("Play docs", self.repo.git("log", "-1", "--format=%s"))
        self.assertEqual(self.repo.git("status", "--porcelain"), "")

        self.add("android/app/src/main/AndroidManifest.xml", play.MAIN.replace("BLUETOOTH_SCAN", "CAMERA"),
                 GOOD + "camera")
        failing = self.state()
        pre_merge.google_play_setup(failing)
        self.assertEqual(failing.rows["Google Play setup"].status, "fail")

    def test_google_play_setup_is_skipped_without_the_tool(self):
        state = self.state()

        pre_merge.google_play_setup(state)

        self.assertEqual(state.rows["Google Play setup"].status, "skipped")

    # CI steps, report and merge ----------------------------------------------

    def test_unknown_ci_steps_need_review(self):
        self.add(".github/workflows/ci.yml", "    steps:\n      - name: Test\n      - name: Deploy\n", GOOD + "ci")
        state = self.state()
        pre_merge.phase_ci_steps(state)
        self.assertEqual(state.rows["CI steps"].status, "review")
        self.assertEqual(state.rows["CI steps"].lines, ["Deploy"])

    def ready_state(self) -> pre_merge.State:
        state = self.state()
        for name in pre_merge.ROW_NAMES:
            state.set(name, "pass", "ok")
        state.end_head = self.repo.git("rev-parse", "HEAD")
        state.save()
        return state

    def test_verdict_resolve_and_merge(self):
        self.add("a.txt", "a", GOOD + "a")
        state = self.ready_state()
        state.set("error handling", "review", "run the review")
        state.end_head = self.repo.git("rev-parse", "HEAD")
        state.save()
        self.assertEqual(pre_merge.verdict(state)[0], 3)
        self.assertEqual(pre_merge.command_merge(["--confirmed"], self.logs), 1)
        self.assertEqual(pre_merge.command_resolve(["error handling", "pass", "no findings"], self.logs), 0)
        code, text = pre_merge.report(pre_merge.State.load(self.logs))
        self.assertEqual(code, 0)
        self.assertIn("(Claude: no findings)", text)

        with self.assertRaises(pre_merge.Failed):
            pre_merge.command_merge([], self.logs)
        self.assertEqual(pre_merge.command_merge(["--confirmed"], self.logs), 0)
        self.assertEqual(self.repo.git("branch", "--show-current"), "develop")
        self.assertEqual(self.repo.git("branch", "--list", "feat/Thing"), "")
        self.assertIn("Merge branch 'feat/Thing' into develop", self.repo.git("log", "-1", "--format=%s"))

    def test_merge_refuses_a_changed_branch(self):
        self.ready_state()
        self.add("a.txt", "a", GOOD + "later")
        self.assertEqual(pre_merge.command_merge(["--confirmed"], self.logs), 1)
        self.assertEqual(self.repo.git("branch", "--show-current"), "feat/Thing")

    def test_run_preconditions(self):
        script = Path(self.cwd) / "tool/pre_merge.py"

        def run(*args: str) -> tuple[int, str]:
            result = subprocess.run([sys.executable, str(script), *args, "--logs", str(self.logs)],
                                    capture_output=True, text=True, env=GIT_ENV)
            return result.returncode, result.stdout

        self.assertIn("--ai-model <name> is required", run("run")[1])
        self.repo.write("dirty.txt", "x")
        code, out = run("run", "--no-commits")
        self.assertEqual(code, 2)
        self.assertIn("isn't clean", out)
        (self.repo.root / "dirty.txt").unlink()
        self.repo.git("switch", "-q", "develop")
        code, out = run("run", "--no-commits")
        self.assertEqual(code, 2)
        self.assertIn("on develop", out)


if __name__ == "__main__":
    unittest.main()
