# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""Tests for release.py, each in a throwaway git repository.

Run: python3 -m unittest discover -s tool -p '*_test.py'
"""

import os
import subprocess
import sys
import tempfile
import datetime
import unittest
from pathlib import Path

RELEASE = Path(__file__).resolve().parent / "release.py"

CHANGELOG = """# Changelog

Intro.

## [Unreleased]

### Added

- A thing.

[Unreleased]: https://github.com/owner/App/commits/develop
"""


# Commits and tags the scripts make need an identity, which CI lacks, and
# no signing, whatever the computer's own git config says.
GIT_ENV = {
    **os.environ,
    "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.com",
    "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.com",
    "GIT_CONFIG_COUNT": "2",
    "GIT_CONFIG_KEY_0": "commit.gpgSign", "GIT_CONFIG_VALUE_0": "false",
    "GIT_CONFIG_KEY_1": "tag.gpgSign", "GIT_CONFIG_VALUE_1": "false",
}


class Repo:
    """A git repository with develop and main, and pubspec version 0.1.0+1."""

    def __init__(self, root: Path):
        self.root = root
        self.git("init", "-q", "-b", "main")
        self.write("pubspec.yaml", "name: app\nversion: 0.1.0+1\n")
        self.commit("chore(app): Milestone 1 - initial")
        self.git("switch", "-q", "-c", "develop")
        self.write("CHANGELOG.md", CHANGELOG)
        self.commit("docs(app): Milestone 1 - changelog")

    def git(self, *args: str) -> str:
        result = subprocess.run(
            ["git", *args], cwd=self.root, env=GIT_ENV, capture_output=True, text=True, check=True,
        )
        return result.stdout.strip()

    def write(self, name: str, text: str) -> None:
        (self.root / name).write_text(text)

    def read(self, name: str) -> str:
        return (self.root / name).read_text()

    def commit(self, message: str) -> None:
        self.git("add", ".")
        self.git("commit", "-q", "-m", message)

    def run(self, *args: str) -> tuple[int, str]:
        result = subprocess.run(
            [sys.executable, str(RELEASE), *args], cwd=self.root, env=GIT_ENV, capture_output=True,
            text=True,
        )
        return result.returncode, result.stdout

    def release(self, version: str, build: int, date: str = "2026-12-08") -> None:
        """Cuts, finishes and tags a release, as the skills would."""
        self.git("switch", "-q", "develop")
        self.git("switch", "-q", "-c", f"release/{version}")
        self.run("set-version", f"{version}+{build}")
        self.run("changelog-cut", version, date)
        self.commit(f"v{version}")
        self.git("switch", "-q", "main")
        self.git("merge", "-q", "--no-ff", "-m", "merge", f"release/{version}")
        self.git("tag", "-a", f"v{version}", "-m", version)
        self.git("switch", "-q", "develop")
        self.git("merge", "-q", "--no-ff", "-m", "merge", f"release/{version}")
        self.git("branch", "-q", "-d", f"release/{version}")


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.repo = Repo(Path(self.temp.name))

    def tearDown(self):
        self.temp.cleanup()

    def test_plan_first_release(self):
        code, out = self.repo.run("plan", "release", "1.0.0")
        self.assertEqual(code, 0, out)
        self.assertIn("branch=release/1.0.0", out)
        self.assertIn("version=1.0.0+2", out)
        self.assertIn("previous=0.1.0", out)
        self.assertNotIn("warning", out)

    def test_plan_rejects_the_wrong_branch(self):
        self.repo.git("switch", "-q", "main")
        code, out = self.repo.run("plan", "release", "1.0.0")
        self.assertEqual(code, 1)
        self.assertIn("cut from develop, but main is checked out", out)

    def test_plan_rejects_a_dirty_tree(self):
        self.repo.write("extra.txt", "x")
        code, out = self.repo.run("plan", "release", "1.0.0")
        self.assertEqual(code, 1)
        self.assertIn("isn't clean", out)

    def test_plan_rejects_bad_and_lower_versions(self):
        self.assertIn("isn't MAJOR.MINOR.PATCH", self.repo.run("plan", "release", "1.0")[1])
        self.assertIn("isn't MAJOR.MINOR.PATCH", self.repo.run("plan", "release", "01.0.0")[1])
        code, out = self.repo.run("plan", "release", "0.1.0")
        self.assertEqual(code, 1)
        self.assertIn("isn't higher than the previous version, 0.1.0", out)

    def test_plan_warns_on_patch_and_skipped_versions(self):
        code, out = self.repo.run("plan", "release", "0.1.2")
        self.assertEqual(code, 0, out)
        self.assertIn("skips a version", out)
        code, out = self.repo.run("plan", "release", "0.1.1")
        self.assertEqual(code, 0, out)
        self.assertIn("only bumps the patch", out)

    def test_plan_rejects_an_open_release_but_ignores_old_ones(self):
        self.repo.git("branch", "release/0.2.0")
        code, out = self.repo.run("plan", "release", "1.0.0")
        self.assertEqual(code, 1)
        self.assertIn("Another release is open: release/0.2.0", out)
        self.repo.git("branch", "-m", "release/0.2.0", "release/0.2.0-OLD")
        code, out = self.repo.run("plan", "release", "1.0.0")
        self.assertEqual(code, 0, out)

    def test_plan_rejects_being_behind_origin(self):
        with tempfile.TemporaryDirectory() as remote:
            self.repo.git("clone", "-q", "--bare", str(self.repo.root), remote)
            self.repo.git("remote", "add", "origin", remote)
            self.repo.git("fetch", "-q", "origin")
            self.repo.write("later.txt", "x")
            self.repo.commit("later")
            self.repo.git("push", "-q", "origin", "develop")
            self.repo.git("reset", "-q", "--hard", "HEAD~1")
            code, out = self.repo.run("plan", "release", "1.0.0")
        self.assertEqual(code, 1)
        self.assertIn("develop is 1 commit(s) behind origin/develop", out)

    def test_build_number_counts_tags_and_open_branches(self):
        self.repo.release("1.0.0", 2)
        code, out = self.repo.run("plan", "release", "1.1.0")
        self.assertIn("version=1.1.0+3", out)
        self.assertIn("previous_tag=v1.0.0", out)
        self.repo.git("switch", "-q", "-c", "release/1.1.0")
        self.repo.run("set-version", "1.1.0+3")
        self.repo.commit("v1.1.0")
        self.repo.git("switch", "-q", "main")
        # A hotfix may start while a release is open, and its build number
        # counts the release's.
        code, out = self.repo.run("plan", "hotfix", "1.0.1")
        self.assertEqual(code, 0, out)
        self.assertIn("version=1.0.1+4", out)
        self.repo.git("branch", "hotfix/1.0.1")
        code, out = self.repo.run("plan", "hotfix", "1.0.1")
        self.assertIn("Another hotfix is open: hotfix/1.0.1", out)

    def test_hotfix_rules(self):
        self.repo.git("switch", "-q", "main")
        code, out = self.repo.run("plan", "hotfix", "0.1.1")
        self.assertEqual(code, 1)
        self.assertIn("no release to hotfix", out)
        self.repo.release("1.0.0", 2)
        self.repo.git("switch", "-q", "main")
        code, out = self.repo.run("plan", "hotfix", "1.0.2")
        self.assertEqual(code, 1)
        self.assertIn("so it's 1.0.1", out)
        code, out = self.repo.run("plan", "hotfix", "1.0.1")
        self.assertEqual(code, 0, out)
        self.assertIn("branch=hotfix/1.0.1", out)
        self.assertIn("version=1.0.1+3", out)
        self.assertIn("hotfix: 1.0.1", self.repo.run("suggest", "hotfix")[1])

    def test_plan_rejects_an_existing_tag(self):
        self.repo.git("tag", "-a", "v1.0.0", "-m", "x")
        code, out = self.repo.run("plan", "release", "1.0.0")
        self.assertEqual(code, 1)
        self.assertIn("The tag v1.0.0 already exists", out)

    def test_set_version(self):
        code, _ = self.repo.run("set-version", "1.0.0+2")
        self.assertEqual(code, 0)
        self.assertEqual(self.repo.read("pubspec.yaml"), "name: app\nversion: 1.0.0+2\n")
        code, out = self.repo.run("set-version", "1.0.0")
        self.assertEqual(code, 1)
        self.assertIn("MAJOR.MINOR.PATCH+BUILD", out)
        self.repo.write("pubspec.yaml", "name: app\n")
        self.assertIn("exactly one `version:` line", self.repo.run("set-version", "1.0.0+2")[1])

    def test_changelog_cut_first_release(self):
        code, out = self.repo.run("changelog-cut", "1.0.0", "2026-12-08")
        self.assertEqual(code, 0, out)
        self.assertEqual(self.repo.read("CHANGELOG.md"), """# Changelog

Intro.

## [Unreleased]

## [1.0.0] - 2026-12-08

### Added

- A thing.

[Unreleased]: https://github.com/owner/App/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/owner/App/releases/tag/v1.0.0
""")
        code, out = self.repo.run("changelog-cut", "1.0.0", "2026-12-08")
        self.assertEqual(code, 1)
        self.assertIn("already has a [1.0.0] section", out)

    def test_changelog_cut_later_release_with_empty_unreleased(self):
        self.repo.release("1.0.0", 2)
        self.repo.git("switch", "-q", "-c", "release/1.1.0")
        code, out = self.repo.run("changelog-cut", "1.1.0", "2027-01-05")
        self.assertEqual(code, 0)
        self.assertIn("[Unreleased] was empty", out)
        text = self.repo.read("CHANGELOG.md")
        self.assertIn("## [Unreleased]\n\n## [1.1.0] - 2027-01-05\n\n## [1.0.0] - 2026-12-08", text)
        self.assertIn("[Unreleased]: https://github.com/owner/App/compare/v1.1.0...HEAD\n"
                      "[1.1.0]: https://github.com/owner/App/compare/v1.0.0...v1.1.0\n"
                      "[1.0.0]: https://github.com/owner/App/releases/tag/v1.0.0\n", text)

    def test_changelog_date_and_notes(self):
        self.repo.run("changelog-cut", "1.0.0", "2026-12-08")
        code, out = self.repo.run("changelog-date", "1.0.0", "2026-12-10")
        self.assertEqual(code, 0, out)
        self.assertIn("## [1.0.0] - 2026-12-10", self.repo.read("CHANGELOG.md"))
        self.assertIn("(unchanged)", self.repo.run("changelog-date", "1.0.0", "2026-12-10")[1])
        code, out = self.repo.run("notes", "1.0.0")
        self.assertEqual((code, out), (0, "### Added\n\n- A thing.\n"))
        self.assertEqual(self.repo.run("notes", "9.9.9")[0], 1)

    def merge_changelogs(self, ours: str, theirs: str, base: str) -> tuple[int, str, str]:
        self.repo.write("ours.md", ours)
        self.repo.write("theirs.md", theirs)
        self.repo.write("base.md", base)
        code, out = self.repo.run("changelog-merge", "ours.md", "theirs.md", "base.md")
        return code, out, self.repo.read("CHANGELOG.md")

    def test_changelog_merge_release_into_develop(self):
        self.repo.git("switch", "-q", "-c", "release/1.0.0")
        self.repo.run("changelog-cut", "1.0.0", "2026-12-08")
        released = self.repo.read("CHANGELOG.md")
        develop = CHANGELOG.replace(
            "- A thing.", "- A thing.\n- Landed after the cut,\n  on two lines."
        ).replace("[Unreleased]:", "### Fixed\n\n- A fix after the cut.\n\n[Unreleased]:")
        code, out, merged = self.merge_changelogs(develop, released, CHANGELOG)
        self.assertEqual(code, 0, out)
        self.assertEqual(merged, """# Changelog

Intro.

## [Unreleased]

### Added

- Landed after the cut,
  on two lines.

### Fixed

- A fix after the cut.

## [1.0.0] - 2026-12-08

### Added

- A thing.

[Unreleased]: https://github.com/owner/App/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/owner/App/releases/tag/v1.0.0
""")

    def test_changelog_merge_hotfix_into_release(self):
        self.repo.release("1.0.0", 2)
        base = self.repo.read("CHANGELOG.md")
        self.repo.git("switch", "-q", "-c", "release/1.1.0")
        self.repo.run("changelog-cut", "1.1.0", "2027-01-05")
        release = self.repo.read("CHANGELOG.md")
        self.repo.git("checkout", "-q", "--", "CHANGELOG.md")
        self.repo.run("changelog-cut", "1.0.1", "2027-01-03")
        hotfix = self.repo.read("CHANGELOG.md")
        code, out, merged = self.merge_changelogs(release, hotfix, base)
        self.assertEqual(code, 0, out)
        self.assertIn("## [Unreleased]\n\n## [1.1.0] - 2027-01-05\n\n## [1.0.1] - 2027-01-03"
                      "\n\n## [1.0.0] - 2026-12-08\n", merged)
        self.assertIn("[Unreleased]: https://github.com/owner/App/compare/v1.1.0...HEAD\n"
                      "[1.1.0]: https://github.com/owner/App/compare/v1.0.1...v1.1.0\n"
                      "[1.0.1]: https://github.com/owner/App/compare/v1.0.0...v1.0.1\n"
                      "[1.0.0]: https://github.com/owner/App/releases/tag/v1.0.0\n", merged)

    def test_changelog_merge_fixes_gits_silent_merge(self):
        # Git merges this without a conflict, but puts the later entry in
        # the released section.
        self.repo.git("switch", "-q", "-c", "release/1.0.0")
        self.repo.run("changelog-cut", "1.0.0", "2026-12-08")
        self.repo.commit("v1.0.0")
        self.repo.git("switch", "-q", "develop")
        self.repo.write("CHANGELOG.md", CHANGELOG.replace("- A thing.", "- A thing.\n- Later."))
        self.repo.commit("later")
        self.repo.git("merge", "--no-ff", "--no-commit", "release/1.0.0")
        self.assertIn("- A thing.\n- Later.\n\n[Unreleased]", self.repo.read("CHANGELOG.md"))
        code, out = self.repo.run("changelog-merge", "release/1.0.0")
        self.assertEqual(code, 0, out)
        merged = self.repo.read("CHANGELOG.md")
        self.assertIn("## [Unreleased]\n\n### Added\n\n- Later.\n\n## [1.0.0] - 2026-12-08"
                      "\n\n### Added\n\n- A thing.\n\n[Unreleased]", merged)

    def test_changelog_check(self):
        self.repo.git("switch", "-q", "-c", "feat/Thing")
        self.repo.write("code.txt", "x")
        self.repo.commit("feat(app): Milestone 1 - thing")
        code, out = self.repo.run("changelog-check", "develop")
        self.assertEqual(code, 1)
        self.assertIn("unreleased=unchanged", out)
        self.assertIn("commit: feat(app): Milestone 1 - thing", out)
        self.repo.write("CHANGELOG.md", CHANGELOG.replace("- A thing.", "- A thing.\n- Another."))
        self.repo.commit("docs(app): Milestone 1 - changelog")
        code, out = self.repo.run("changelog-check", "develop")
        self.assertEqual(code, 0, out)
        self.assertIn("unreleased=added", out)

    def test_changelog_check_passes_without_feat_or_fix(self):
        self.repo.git("switch", "-q", "-c", "chore/Thing")
        self.repo.write("code.txt", "x")
        self.repo.commit("chore(app): Milestone 1 - thing")
        self.assertEqual(self.repo.run("changelog-check", "develop")[0], 0)

    def test_check_finish(self):
        self.repo.git("switch", "-q", "-c", "release/1.0.0")
        code, out = self.repo.run("check-finish")
        self.assertEqual(code, 1)
        self.assertIn("pubspec.yaml's version is 0.1.0, but the branch is 1.0.0", out)
        self.assertIn("no [1.0.0] section", out)
        self.repo.run("set-version", "1.0.0+2")
        self.repo.run("changelog-cut", "1.0.0", "2026-12-08")
        self.repo.commit("v1.0.0")
        code, out = self.repo.run("check-finish")
        self.assertEqual(code, 0, out)
        self.assertIn("version=1.0.0+2", out)
        self.assertIn("tag=v1.0.0", out)

    def test_check_finish_needs_main_and_a_new_build(self):
        self.repo.git("switch", "-q", "-c", "release/1.0.0")
        self.repo.run("set-version", "1.0.0+1")
        self.repo.run("changelog-cut", "1.0.0", "2026-12-08")
        self.repo.commit("v1.0.0")
        self.repo.git("switch", "-q", "main")
        self.repo.write("fix.txt", "x")
        self.repo.commit("a fix on main")
        self.repo.git("switch", "-q", "release/1.0.0")
        code, out = self.repo.run("check-finish")
        self.assertEqual(code, 1)
        self.assertIn("Build 1 isn't higher than build 1", out)
        self.assertIn("doesn't contain main", out)

    def test_check_finish_on_another_branch(self):
        code, out = self.repo.run("check-finish")
        self.assertEqual(code, 1)
        self.assertIn("develop isn't a release/X.Y.Z or hotfix/X.Y.Z branch", out)


def release_module():
    sys.path.insert(0, str(RELEASE.parent))
    import release
    return release


class FlowTest(unittest.TestCase):
    """The whole flow, as the skills run it: cut, commit-cut,
    finish-prepare and finish-merge."""

    AI = ["--ai-model", "Claude Test"]

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.repo = Repo(Path(self.temp.name))
        self.today = datetime.date.today().isoformat()
        self.notes = str(Path(self.temp.name).parent / f"notes-{os.getpid()}.md")

    def tearDown(self):
        self.temp.cleanup()
        Path(self.notes).unlink(missing_ok=True)

    def complete(self, version: str) -> None:
        text = self.repo.read("CHANGELOG.md").replace(
            f"## [{version}] - {self.today}\n\n",
            f"## [{version}] - {self.today}\n\nThe release.\n\n"
            "### Requirements\n\n- A phone.\n\n### Known limitations\n\n- None.\n\n", 1)
        self.repo.write("CHANGELOG.md", text)

    def cut_release(self, version: str) -> None:
        self.repo.git("switch", "-q", "develop")
        code, out = self.repo.run("cut", "release", version)
        self.assertEqual(code, 0, out)
        self.complete(version)
        code, out = self.repo.run("commit-cut", *self.AI)
        self.assertEqual(code, 0, out)

    def test_cut(self):
        code, out = self.repo.run("cut", "release", "1.0.0")
        self.assertEqual(code, 0, out)
        self.assertEqual(self.repo.git("branch", "--show-current"), "release/1.0.0")
        self.assertIn("version: 1.0.0+2", self.repo.read("pubspec.yaml"))
        self.assertIn(f"## [1.0.0] - {self.today}\n\n### Added\n\n- A thing.",
                      self.repo.read("CHANGELOG.md"))
        self.assertIn("Requirements, from the projects:", out)
        self.assertNotIn("write the entry from this history", out)

    def test_cut_prints_the_history_when_unreleased_is_empty(self):
        self.repo.write("CHANGELOG.md", CHANGELOG.replace("### Added\n\n- A thing.\n\n", ""))
        self.repo.commit("feat(app): Milestone 1 - empty")
        code, out = self.repo.run("cut", "release", "1.0.0")
        self.assertEqual(code, 0, out)
        self.assertIn("write the entry from this history", out)
        self.assertIn("feat(app): Milestone 1 - empty", out)

    def test_cut_stops_on_errors_and_warnings(self):
        self.repo.git("switch", "-q", "main")
        self.assertEqual(self.repo.run("cut", "release", "1.0.0")[0], 1)
        self.repo.git("switch", "-q", "develop")
        code, out = self.repo.run("cut", "release", "0.1.1")
        self.assertEqual(code, 3)
        self.assertIn("rerun with --accept-warnings", out)
        self.assertEqual(self.repo.git("branch", "--show-current"), "develop")
        code, out = self.repo.run("cut", "release", "0.1.1", "--accept-warnings")
        self.assertEqual(code, 0, out)

    def test_commit_cut(self):
        self.repo.run("cut", "release", "1.0.0")
        code, out = self.repo.run("commit-cut", *self.AI)
        self.assertEqual(code, 1)
        self.assertIn("has no `### Requirements`", out)
        self.complete("1.0.0")
        self.repo.write("notes.txt", "x")
        code, out = self.repo.run("commit-cut", *self.AI)
        self.assertEqual(code, 1)
        self.assertIn("also changed: notes.txt", out)
        (self.repo.root / "notes.txt").unlink()
        self.assertIn("--ai-model <value> is required", self.repo.run("commit-cut")[1])
        code, out = self.repo.run("commit-cut", *self.AI)
        self.assertEqual(code, 0, out)
        message = self.repo.git("log", "-1", "--format=%B")
        self.assertTrue(message.startswith("chore(heart_rate_monitor): Milestone 1 - v1.0.0\n\n"
                                           "- Set the version to 1.0.0+2"), message)
        self.assertIn("- Move the Unreleased changelog entries into 1.0.0's section", message)
        self.assertTrue(message.endswith("[AI-Generated 100% Claude Test]"), message)
        lines = release_module().wrap_bullet("Run finish-prepare and then " + "finish-merge " * 6)
        self.assertTrue(all(not line.endswith("-") for line in lines), lines)
        self.assertEqual(self.repo.git("status", "--porcelain"), "")

    def test_finish(self):
        self.cut_release("1.0.0")
        # develop moves on after the cut: a new entry and a new dependency.
        self.repo.git("switch", "-q", "develop")
        self.repo.write("CHANGELOG.md", CHANGELOG.replace("- A thing.", "- A thing.\n- Later."))
        self.repo.write("pubspec.yaml", "name: app\nversion: 0.1.0+1\ndependencies: {}\n")
        self.repo.commit("feat(app): Milestone 1 - later")
        self.repo.git("switch", "-q", "release/1.0.0")

        code, out = self.repo.run("finish-prepare", *self.AI)
        self.assertEqual(code, 0, out)
        self.assertIn("already dated", out)
        code, out = self.repo.run("finish-merge")
        self.assertEqual(code, 1)
        self.assertIn("only after the user said yes", out)

        code, out = self.repo.run("finish-merge", "--confirmed", "--notes-out", self.notes)
        self.assertEqual(code, 0, out)
        self.assertEqual(self.repo.git("describe", "--exact-match", "main"), "v1.0.0")
        self.assertIn("PulseLink 1.0.0 (build 2)", self.repo.git("tag", "-n1", "v1.0.0"))
        self.assertEqual(self.repo.git("branch", "--show-current"), "develop")
        self.assertEqual(self.repo.git("branch", "--list", "release/*"), "")
        self.assertEqual(self.repo.read("pubspec.yaml"),
                         "name: app\nversion: 1.0.0+2\ndependencies: {}\n")
        changelog = self.repo.read("CHANGELOG.md")
        self.assertIn("## [Unreleased]\n\n### Added\n\n- Later.\n\n## [1.0.0]", changelog)
        self.assertEqual(Path(self.notes).read_text(), "The release.\n\n### Requirements\n\n- A phone."
                         "\n\n### Known limitations\n\n- None.\n\n### Added\n\n- A thing.\n")
        self.assertIn("git push origin main develop v1.0.0", out)
        self.assertEqual(self.repo.git("status", "--porcelain"), "")

    def test_finish_two_releases_in_a_row(self):
        # develop never contains main's own merge commits, only the work
        # they bring, so the second release still counts as containing main.
        self.cut_release("1.0.0")
        code, out = self.repo.run("finish-merge", "--confirmed", "--notes-out", self.notes)
        self.assertEqual(code, 0, out)
        self.cut_release("1.1.0")
        code, out = self.repo.run("finish-prepare", *self.AI)
        self.assertEqual(code, 0, out)
        code, out = self.repo.run("finish-merge", "--confirmed", "--notes-out", self.notes)
        self.assertEqual(code, 0, out)
        self.assertEqual(self.repo.git("describe", "--exact-match", "main"), "v1.1.0")

    def test_finish_a_hotfix_with_a_release_open(self):
        self.cut_release("1.0.0")
        self.repo.run("finish-merge", "--confirmed", "--notes-out", self.notes)
        self.cut_release("1.1.0")
        self.assertIn("version: 1.1.0+3", self.repo.read("pubspec.yaml"))

        # An urgent fix while 1.1.0 is in testing.
        self.repo.git("switch", "-q", "main")
        code, out = self.repo.run("cut", "hotfix", "1.0.1")
        self.assertEqual(code, 0, out)
        self.assertIn("version: 1.0.1+4", self.repo.read("pubspec.yaml"))
        Path(self.repo.root / "docs").mkdir()
        self.repo.write("docs/fix.md", "fixed")
        self.repo.commit("fix(app): Milestone 1 - the fix")
        text = self.repo.read("CHANGELOG.md").replace(
            f"## [1.0.1] - {self.today}\n\n", f"## [1.0.1] - {self.today}\n\n### Fixed\n\n- A bug.\n\n", 1)
        self.repo.write("CHANGELOG.md", text)
        code, out = self.repo.run("commit-cut", *self.AI)
        self.assertEqual(code, 0, out)

        # The release can't finish first: main would go from 1.1.0 back to
        # 1.0.1 when the hotfix finished.
        self.repo.git("switch", "-q", "release/1.1.0")
        code, out = self.repo.run("finish-prepare", *self.AI)
        self.assertEqual(code, 1)
        self.assertIn("hotfix/1.0.1 is open: finish it first", out)
        code, out = self.repo.run("finish-merge", "--confirmed", "--notes-out", self.notes)
        self.assertEqual(code, 1)
        self.assertEqual(self.repo.run("check-finish")[0], 0)

        self.repo.git("switch", "-q", "hotfix/1.0.1")
        code, out = self.repo.run("finish-merge", "--confirmed", "--notes-out", self.notes)
        self.assertEqual(code, 0, out)
        self.assertEqual(self.repo.git("describe", "--exact-match", "main"), "v1.0.1")
        self.assertIn("release/1.1.0: merged hotfix/1.0.1", out)
        self.assertIn("git push origin main develop release/1.1.0 v1.0.1", out)
        self.assertIn("version: 1.0.1+4", self.repo.read("pubspec.yaml"))

        # The release now has the fix, and a build number above the hotfix's.
        self.repo.git("switch", "-q", "release/1.1.0")
        self.assertIn("version: 1.1.0+5", self.repo.read("pubspec.yaml"))
        self.assertTrue((self.repo.root / "docs/fix.md").exists())
        changelog = self.repo.read("CHANGELOG.md")
        self.assertLess(changelog.index("## [1.1.0]"), changelog.index("## [1.0.1]"))

        code, out = self.repo.run("finish-prepare", *self.AI)
        self.assertEqual(code, 0, out)
        code, out = self.repo.run("finish-merge", "--confirmed", "--notes-out", self.notes)
        self.assertEqual(code, 0, out)
        self.assertEqual(self.repo.git("describe", "--exact-match", "main"), "v1.1.0")
        self.repo.git("switch", "-q", "main")
        self.assertIn("version: 1.1.0+5", self.repo.read("pubspec.yaml"))
        self.assertTrue((self.repo.root / "docs/fix.md").exists())

    def test_finish_stops_when_develop_conflicts(self):
        self.cut_release("1.0.0")
        self.repo.write("code.txt", "release")
        self.repo.commit("fix(app): Milestone 1 - release fix")
        self.repo.git("switch", "-q", "develop")
        self.repo.write("code.txt", "develop")
        self.repo.commit("feat(app): Milestone 1 - develop change")
        self.repo.git("switch", "-q", "release/1.0.0")
        code, out = self.repo.run("finish-merge", "--confirmed", "--notes-out", self.notes)
        self.assertEqual(code, 2, out)
        self.assertIn("conflicts in code.txt", out)
        self.assertIn("main is merged and tagged; develop isn't", out)
        self.assertEqual(self.repo.git("status", "--porcelain"), "")
        self.assertIn("release/1.0.0", self.repo.git("branch", "--list", "release/*"))



if __name__ == "__main__":
    unittest.main()
