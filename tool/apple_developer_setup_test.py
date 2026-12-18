# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""Tests for apple_developer_setup.py, on small projects in a temporary
folder, and on the real one: its checklist must be up to date.

Run from the repo root: python3 -m unittest discover -s tool -p '*_test.py'
"""

from __future__ import annotations

import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import apple_developer_setup as setup  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent

PROJECT = """// !$*UTF8*$!
{
	objects = {
		P0 /* Project */ = {isa = PBXProject; buildConfigurationList = PL; targets = (T1 /* App */, T2, T3);};
		PL = {isa = XCConfigurationList; buildConfigurations = (PR /* Release */, PD);};
		PR = {isa = XCBuildConfiguration; name = Release; buildSettings = {APP_ID = com.example.app;};};
		PD = {isa = XCBuildConfiguration; name = Debug; buildSettings = {APP_ID = "com.example.app.debug";};};
		T1 = {isa = PBXNativeTarget; name = App; productType = "com.apple.product-type.application";
			buildConfigurationList = L1;};
		L1 = {isa = XCConfigurationList; buildConfigurations = (A1, A2);};
		A1 = {isa = XCBuildConfiguration; name = Release; buildSettings = {
			PRODUCT_BUNDLE_IDENTIFIER = "$(APP_ID)"; DEVELOPMENT_TEAM = TEAM1;
			CODE_SIGN_ENTITLEMENTS = App/App.entitlements; INFOPLIST_FILE = App/Info.plist;};};
		A2 = {isa = XCBuildConfiguration; name = Debug; buildSettings = {PRODUCT_BUNDLE_IDENTIFIER = "${APP_ID}";};};
		T2 = {isa = PBXNativeTarget; name = Watch; productType = "com.apple.product-type.application";
			buildConfigurationList = L2;};
		L2 = {isa = XCConfigurationList; buildConfigurations = (W1);};
		W1 = {isa = XCBuildConfiguration; name = Release; buildSettings = {
			PRODUCT_BUNDLE_IDENTIFIER = "$(APP_ID).watchkitapp";
			INFOPLIST_KEY_UIBackgroundModes = "workout-processing";};};
		T3 = {isa = PBXNativeTarget; name = Tests; productType = "com.apple.product-type.bundle.unit-test";
			buildConfigurationList = L3;};
		L3 = {isa = XCConfigurationList; buildConfigurations = (X1);};
		X1 = {isa = XCBuildConfiguration; name = Release; buildSettings = {PRODUCT_BUNDLE_IDENTIFIER = tests;};};
	};
	rootObject = P0 /* Project */;
}
"""

ENTITLEMENTS = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
	<key>com.apple.developer.default-data-protection</key>
	<string>NSFileProtectionCompleteUntilFirstUserAuthentication</string>
	<key>com.apple.security.application-groups</key>
	<array><string>group.com.example</string></array>
	<key>keychain-access-groups</key>
	<array><string>$(AppIdentifierPrefix)com.example.app</string></array>
</dict></plist>
"""

INFO = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
	<key>UIBackgroundModes</key><array><string>bluetooth-central</string></array>
</dict></plist>
"""

EXPORT = """<?xml version="1.0" encoding="UTF-8"?>
<!--
  A note, as Apple's parser allows: flutter build ipa --export-options-plist=x
-->
<plist version="1.0"><dict>
	<key>method</key><string>release-testing</string>
	<key>teamID</key><string>TEAM1</string>
	<key>signingCertificate</key><string>Apple Distribution</string>
	<key>provisioningProfiles</key><dict>
		<key>com.example.app</key><string>App Profile</string>
		<key>com.example.app.watchkitapp</key><string>Watch Profile</string>
	</dict>
</dict></plist>
"""


class AppleDeveloperSetupTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.write("ios/Runner.xcodeproj/project.pbxproj", PROJECT)
        self.write("ios/App/App.entitlements", ENTITLEMENTS)
        self.write("ios/App/Info.plist", INFO)
        self.write("ios/ExportOptions-Release.plist", EXPORT)

    def tearDown(self):
        self.temp.cleanup()

    def write(self, path: str, text: str) -> None:
        full = self.root / path
        full.parent.mkdir(parents=True, exist_ok=True)
        full.write_text(text)

    def test_reads_each_app_in_each_configuration(self):
        found = setup.read_setup(self.root)

        self.assertEqual(found.team, "TEAM1")
        self.assertEqual(found.problems, [])
        apps = {(a.configuration, a.target): a for a in found.apps}
        self.assertEqual(sorted(apps), [("Debug", "App"), ("Release", "App"), ("Release", "Watch")])
        release = apps[("Release", "App")]
        self.assertEqual(release.bundle_id, "com.example.app")
        self.assertEqual(release.capabilities, [
            "Data Protection: Protected Until First User Authentication",
            "App Groups: group.com.example",
        ])
        self.assertEqual(release.background_modes, ["bluetooth-central"])
        self.assertEqual(apps[("Debug", "App")].bundle_id, "com.example.app.debug")
        self.assertEqual(apps[("Release", "Watch")].bundle_id, "com.example.app.watchkitapp")
        self.assertEqual(apps[("Release", "Watch")].background_modes, ["workout-processing"])
        self.assertEqual([(p.bundle_id, p.kind, p.name) for p in found.profiles], [
            ("com.example.app", "Ad Hoc", "App Profile"),
            ("com.example.app.watchkitapp", "Ad Hoc", "Watch Profile"),
        ])

    def test_renders_apps_profiles_and_background_modes(self):
        text = setup.render(setup.read_setup(self.root))

        self.assertIn("| Release | App | `com.example.app` | Data Protection: Protected Until First User "
                      "Authentication, App Groups: group.com.example | you |", text)
        self.assertIn("| Debug | App | `com.example.app.debug` | none | Xcode (automatic signing) |", text)
        self.assertIn("| Release | `com.example.app.watchkitapp` | Ad Hoc | Watch Profile | Apple Distribution |",
                      text)
        self.assertIn("App: bluetooth-central; Watch: workout-processing.", text)
        self.assertNotIn("tests", text)

    def test_an_unknown_entitlement_is_a_problem(self):
        self.write("ios/App/App.entitlements", ENTITLEMENTS.replace(
            "keychain-access-groups", "com.apple.developer.something-new"))

        problems = setup.read_setup(self.root).problems

        self.assertEqual(len(problems), 1)
        self.assertIn("com.apple.developer.something-new", problems[0])

    def test_an_app_the_export_options_dont_sign_is_a_problem(self):
        self.write("ios/ExportOptions-Release.plist", EXPORT.replace(
            "<key>com.example.app.watchkitapp</key><string>Watch Profile</string>", ""))

        problems = setup.read_setup(self.root).problems

        self.assertEqual(len(problems), 1)
        self.assertIn("com.example.app.watchkitapp", problems[0])

    def test_a_profile_for_no_app_is_a_problem(self):
        self.write("ios/ExportOptions-Release.plist", EXPORT.replace(
            "com.example.app.watchkitapp", "com.example.other"))

        problems = setup.read_setup(self.root).problems

        self.assertTrue(any("com.example.other" in p and "no app" in p for p in problems))

    def test_a_missing_entitlements_file_is_a_problem(self):
        (self.root / "ios/App/App.entitlements").unlink()

        self.assertIn("doesn't exist", setup.read_setup(self.root).problems[0])

    def test_rewrites_only_the_generated_part(self):
        text = f"Intro\n{setup.BEGIN}\nold\n{setup.END}\nOutro\n"

        self.assertEqual(setup.update(text, "new"), "Intro\nnew\nOutro\n")
        with self.assertRaises(setup.ProjectError):
            setup.update("no markers", "new")

    def test_check_reports_an_out_of_date_checklist_and_changes_nothing(self):
        self.write("docs/apple-developer-setup.md", f"{setup.BEGIN}\nold\n{setup.END}\n")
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
                         "docs/apple-developer-setup.md is out of date: run tool/apple_developer_setup.py")


if __name__ == "__main__":
    unittest.main()
