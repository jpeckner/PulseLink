# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""Tests for error_handling_scan.py, each in a throwaway repository.

Run from the repo root: python3 -m unittest discover -s tool -p '*_test.py'
"""

from __future__ import annotations

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCAN = Path(__file__).resolve().parent / "error_handling_scan.py"
sys.path.insert(0, str(SCAN.parent))
from release_test import GIT_ENV  # noqa: E402

BAD = """\
import 'dart:developer' as developer;

class Source {
  Source({TrackerService? tracker});

  final _tracker = TrackerService();

  Future<void> read() async {
    try {
      await _channel.read();
    } catch (error) {
      throw error;
    }
    try {
      await _channel.read();
    } on StateError catch (_) {
      developer.log('failed');
    }
    try {
      await _channel.read();
    } on PlatformException catch (_) {
    }
    final _ = _channel.write();
  }

  Future<void> close() async {
    await _channel.close();
    super.close();
  }
}
"""

GOOD = """\
extension on Object {
  Object get value => this;
}

class Source {
  Source({required TrackerService tracker}) : _tracker = tracker;

  Future<Result> read() async {
    try {
      return Result.ok(await _channel.read());
    } on PlatformException catch (error, stackTrace) {
      _tracker.logError(error, stackTrace);
      return const Result.failed();
    }
  }

  void start() {
    // The channel never emits errors; see its contract.
    _subscription = _channel.events.listen(_onEvent);
    _other = _channel.more.listen(_onEvent, onError: _onError);
    // Discarded: a failed write is retried on the next sample.
    final _ = _channel.write();
  }

  @override
  Future<void> close() async {
    try {
      await _channel.close();
    } finally {
      await super.close();
    }
  }
}
"""


class ScanTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.git("init", "-q", "-b", "develop")
        (self.root / "README.md").write_text("x")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "initial")
        self.git("switch", "-q", "-c", "feat/Thing")

    def tearDown(self):
        self.temp.cleanup()

    def git(self, *args: str) -> None:
        subprocess.run(["git", *args], cwd=self.root, env=GIT_ENV, check=True, capture_output=True)

    def write(self, path: str, text: str) -> None:
        full = self.root / path
        full.parent.mkdir(parents=True, exist_ok=True)
        full.write_text(text)

    def scan(self, *args: str) -> tuple[int, str]:
        result = subprocess.run([sys.executable, str(SCAN), *args], cwd=self.root, capture_output=True,
                                text=True)
        return result.returncode, result.stdout

    def test_finds_each_rule_break(self):
        self.write("lib/data/source.dart", BAD)
        code, out = self.scan()
        self.assertEqual(code, 1, out)
        findings = out.split("== Findings")[1].split("== To check")[0]
        for line, rule in ((4, "tracker"), (6, "tracker"), (11, "specific-catch"), (12, "rethrow"),
                           (16, "specific-catch"), (17, "tracker"), (21, "swallowed"), (23, "discard"),
                           (26, "cleanup")):
            self.assertIn(f"lib/data/source.dart:{line} [{rule}]", findings)
        self.assertIn("[failure-test] no test of Source", out)

    def test_passes_code_that_follows_the_rule(self):
        self.write("lib/data/source.dart", GOOD)
        self.write("test/source_test.dart", "Source(tracker: t, channel: FailingChannel());")
        code, out = self.scan()
        self.assertEqual(code, 0, out)
        self.assertIn("== Findings (0)", out)
        self.assertNotIn("[listen]", out)
        self.assertIn("[cleanup] close(): read it", out)
        self.assertIn("== Tests (0)", out)

    def test_only_changed_lines_count(self):
        self.write("lib/data/source.dart", BAD)
        self.git("add", ".")
        self.git("commit", "-q", "-m", "bad")
        self.git("switch", "-q", "-c", "feat/Later")
        self.git("branch", "-f", "develop", "feat/Thing")
        self.write("lib/data/source.dart", BAD.replace("class Source {", "class Source {\n  // A note."))
        code, out = self.scan()
        self.assertEqual(code, 0, out)
        self.assertIn("lib/data/source.dart", out.split("== Findings")[0])

    def test_sealed_cases_need_tests(self):
        self.write("lib/data/result.dart", "sealed class Result {}\nclass Ok extends Result {}\n"
                   "class Failed extends Result {}\n")
        self.write("test/result_test.dart", "expect(result, isA<Ok>());")
        _, out = self.scan()
        self.assertIn("no test mentions Failed, a case of Result", out)
        self.assertNotIn("no test mentions Ok", out)


if __name__ == "__main__":
    unittest.main()
