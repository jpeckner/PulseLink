# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""Tests for google_play_setup.py, on small projects in a temporary folder,
and on the real one: its checklist must be up to date.

Run from the repo root: python3 -m unittest discover -s tool -p '*_test.py'
"""

from __future__ import annotations

import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import google_play_setup as setup  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent

GRADLE = """// The release id. applicationId = "com.example.commented"
val releaseId = "com.example.app"

android {
    defaultConfig {
        applicationId = releaseId
    }
    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
        }
        getByName("profile") {
            // applicationIdSuffix = ".ignored"
        }
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

androidComponents {
    onVariants(selector().withBuildType("profile")) { variant ->
        variant.applicationId.set("$releaseId.profile")
    }
}
"""

MAIN = """<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">
    <uses-permission android:name="android.permission.BLUETOOTH_SCAN" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_CONNECTED_DEVICE" />
    <uses-permission android:name="android.permission.READ_PHONE_STATE" tools:node="remove" />
</manifest>
"""

DEBUG = """<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
</manifest>
"""


class GooglePlaySetupTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.write("android/app/build.gradle.kts", GRADLE)
        self.write("android/app/src/main/AndroidManifest.xml", MAIN)
        self.write("android/app/src/debug/AndroidManifest.xml", DEBUG)

    def tearDown(self):
        self.temp.cleanup()

    def write(self, path: str, text: str) -> None:
        full = self.root / path
        full.parent.mkdir(parents=True, exist_ok=True)
        full.write_text(text)

    def test_reads_ids_signing_and_permissions(self):
        found = setup.read_setup(self.root)

        self.assertEqual(found.problems, [])
        self.assertEqual(found.release_signing, "debug")
        builds = {b.build_type: b for b in found.builds}
        self.assertEqual(builds["release"].application_id, "com.example.app")
        self.assertEqual(builds["profile"].application_id, "com.example.app.profile")
        self.assertEqual(builds["debug"].application_id, "com.example.app.debug")
        self.assertEqual(builds["release"].permissions, [
            "android.permission.BLUETOOTH_SCAN", "android.permission.FOREGROUND_SERVICE_CONNECTED_DEVICE"])
        self.assertIn("android.permission.INTERNET", builds["debug"].permissions)

    def test_renders_declarations_signing_and_data_safety(self):
        text = setup.render(setup.read_setup(self.root))

        self.assertIn("| `BLUETOOTH_SCAN` | none needed |", text)
        self.assertIn("| `FOREGROUND_SERVICE_CONNECTED_DEVICE` | Foreground service permissions: "
                      "CONNECTED_DEVICE |", text)
        self.assertIn("signed with the debug key", text)
        self.assertIn("`INTERNET` (debug)", text)
        self.assertIn("no `INTERNET` permission", text)

    def test_a_release_with_internet_must_list_what_it_sends(self):
        self.write("android/app/src/main/AndroidManifest.xml", MAIN.replace("BLUETOOTH_SCAN", "INTERNET"))

        text = setup.render(setup.read_setup(self.root))

        self.assertIn("must list whatever it sends", text)

    def test_a_release_signing_config(self):
        self.write("android/app/build.gradle.kts", GRADLE.replace('getByName("debug")', 'getByName("upload")'))

        text = setup.render(setup.read_setup(self.root))

        self.assertIn("signed with the `upload` signing config", text)

    def test_an_unknown_permission_is_a_problem(self):
        self.write("android/app/src/debug/AndroidManifest.xml", DEBUG.replace("INTERNET", "CAMERA"))

        problems = setup.read_setup(self.root).problems

        self.assertEqual(len(problems), 1)
        self.assertIn("android.permission.CAMERA", problems[0])

    def test_build_types_sharing_an_id_are_a_problem(self):
        self.write("android/app/build.gradle.kts", GRADLE.replace('applicationIdSuffix = ".debug"', ""))

        problems = setup.read_setup(self.root).problems

        self.assertEqual(len(problems), 1)
        self.assertIn("share an application ID", problems[0])
        self.assertIn("debug com.example.app", problems[0])

    def test_no_application_id_is_an_error(self):
        self.write("android/app/build.gradle.kts", GRADLE.replace("applicationId = releaseId", ""))

        with self.assertRaises(setup.ProjectError):
            setup.read_setup(self.root)

    def test_check_reports_an_out_of_date_checklist_and_changes_nothing(self):
        self.write("docs/google-play-setup.md", f"{setup.BEGIN}\nold\n{setup.END}\n")
        cwd = os.getcwd()
        os.chdir(self.root)
        try:
            self.assertEqual(setup.main(["--check"]), 1)
            self.assertIn("old", (self.root / setup.DOC).read_text())
            self.assertEqual(setup.main([]), 0)
            self.assertEqual(setup.main(["--check"]), 0)
        finally:
            os.chdir(cwd)

    def test_the_real_checklist_is_up_to_date(self):
        found = setup.read_setup(ROOT)

        self.assertEqual(found.problems, [])
        wanted = setup.update((ROOT / setup.DOC).read_text(), setup.render(found))
        self.assertEqual((ROOT / setup.DOC).read_text(), wanted,
                         "docs/google-play-setup.md is out of date: run tool/google_play_setup.py")


if __name__ == "__main__":
    unittest.main()
