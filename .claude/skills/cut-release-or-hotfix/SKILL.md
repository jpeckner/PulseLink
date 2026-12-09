---
name: cut-release-or-hotfix
description: Cut a PulseLink `release/X.Y.Z` branch from `develop` or a `hotfix/X.Y.Z` branch from `main`. Checks the right base is checked out, clean and up to date, that no other release or hotfix is open, and that the version is higher than the last one; gives the build number the next unused number; then on the new branch sets the version in pubspec.yaml, moves CHANGELOG.md's Unreleased entries into the new version's entry, brings README.md and the docs up to date, and commits. Use when asked to cut, start or prepare a release or hotfix, or to "bump the version for a release", even if the user doesn't name this skill. Finishing one (merging into main and tagging) is the finish-release-or-hotfix skill.
argument-hint: <release|hotfix> [X.Y.Z]
---

# Cut a release or hotfix

Start a release or hotfix branch with the version bumped and the changelog and docs ready, so what's left is checking it. docs/git-workflow.md's "Releases" and "Hotfixes" sections describe the whole process; this skill is its first half. **It doesn't merge, tag or push anything.**

## Input

Arguments: `$ARGUMENTS`

- The kind: `release` (new features, from `develop`) or `hotfix` (an urgent fix to the released app, from `main`). If it's missing, ask.
- The version, `MAJOR.MINOR.PATCH`. If it's missing, run `python3 tool/release.py suggest <kind>` and ask the user which one, showing what it prints. Any other text is a note from the user, and notes override this skill's defaults.

## Ground rules

- `tool/release.py` does the mechanical parts (checks, version numbers, the pubspec and changelog edits); its docstring lists its commands. Use it rather than editing those by hand, so they're done the same way each time.
- Stage files by path, never with `git add -A`, `git add .` or `git commit -a`.
- Commit messages follow `.gitmessage` and the recent commits: `chore(heart_rate_monitor): Milestone <N> - v<X.Y.Z>`, with `<N>` from the latest commit on the base. The subject must be 50 characters or less: measure it. The body is a short bullet list wrapped at 72, ending with `[AI-Generated 100% Claude <model>]`. Don't add a `Co-Authored-By` line; this repo's commits don't use one.
- Never push, and never delete or reset a branch. If something is in the way, stop and say what.

## 1. Check the cut can start

```bash
git remote | grep -qx origin && git fetch origin --prune --tags
python3 tool/release.py plan <kind> <X.Y.Z>
```

`plan` fails (exit 1) and prints `error:` lines if:
- the base isn't checked out (`develop` for a release, `main` for a hotfix), the working tree isn't clean, or the base is behind `origin`;
- another `release/` or `hotfix/` branch exists, here or on `origin` (branches ending in `-OLD` were set aside and don't count);
- the branch or the tag `vX.Y.Z` already exists;
- the version isn't higher than the previous one: the base's `pubspec.yaml` and every `v*` tag;
- for a hotfix: there's no release tag yet, `main` doesn't contain the latest one, or the version isn't exactly the latest release's next patch.

On an error, stop and report each line. Don't fix them yourself: each is the user's call (which branch to finish first, whether to pull).

`warning:` lines don't stop the cut: a release that only bumps the patch, or one that skips a version. Show each to the user and ask whether to go on with that version, unless their request already said they wanted it.

Then note what it prints: `branch`, `base`, `version` (`X.Y.Z+N`, with the next unused build number), `previous` and `previous_tag`.

## 2. Cut the branch and bump the version

```bash
git switch -c <branch>
python3 tool/release.py set-version <X.Y.Z+N>
```

`pubspec.yaml` is the one place the version lives: Flutter passes it to the iPhone and watch apps (`FLUTTER_BUILD_NAME` and `FLUTTER_BUILD_NUMBER`) and to Android (`versionName` and `versionCode`). The build number goes up by one for every build that leaves the machine, across releases and hotfixes, since the App Store and Android refuse a build number they've already seen; `plan` already took the highest one in use.

## 3. The changelog entry

```bash
python3 tool/release.py changelog-cut <X.Y.Z> $(date +%F)
```

This moves the `[Unreleased]` entries into a new `## [X.Y.Z] - <date>` section, leaves `[Unreleased]` empty above it, and updates the links at the bottom (`[Unreleased]` now compares from `vX.Y.Z`, and `[X.Y.Z]` compares from the previous tag). The date is when the cut started; the finish skill sets the release date.

Then edit the new section by hand:
- **If `[Unreleased]` was empty** (it warns), write the entries from what's changed since the last release: `git log --first-parent --format='%h %s' <previous_tag or the root>..HEAD` for the merges, and the `feat` and `fix` commits under them. Each entry says what the user sees, not how it's built. For a first release, summarize what the app does, milestone by milestone, from the build plan and the README.
- **Group them** under Keep a Changelog's headings, in this order, leaving out empty ones: Added, Changed, Deprecated, Removed, Fixed, Security.
- **Open the section** with a sentence or two: what the release is (the milestones it covers), and its build number.
- **Requirements and Known limitations:** end the section with these two headings. Copy them from the previous release's section, if there is one, and bring them up to date: drop limitations this release removes, and add new ones. Check requirements against the code: `minSdk` in `android/app/build.gradle.kts`, and `IPHONEOS_DEPLOYMENT_TARGET` and `WATCHOS_DEPLOYMENT_TARGET` in `ios/Runner.xcodeproj/project.pbxproj`.
- **Hotfix:** usually just Fixed, plus a line saying which release it fixes.

## 4. README and other docs

- **`README.md`:** the Status section names the latest release and links to the changelog, such as "Version 1.0.0 covers Milestones 1-6; see the [changelog](CHANGELOG.md) for what it does, what it needs and its known limitations." Update that sentence, and the milestone checklist if it's out of date. Then read the intro and feature descriptions: anything that describes unreleased or planned work as done must say it's planned.
- **Other docs:** search for the previous version, which may be stale:
  ```bash
  git grep -nF '<previous>' -- '*.md' ':!CHANGELOG.md' ':!docs/learning-log.md'
  ```
  The learning log and the changelog's history are records, so they keep old versions. For each other hit, update it if it describes the current release, and ask if you can't tell.
- Don't change code. A release branch holds only what the release needs: the bump, the changelog, the docs, and later the fixes that checking it turns up. New features wait for the next release.

## 5. Commit

`git status --porcelain` must list only `pubspec.yaml`, `CHANGELOG.md`, and the docs you edited. If anything else changed, stop and ask. Stage those by path and commit, such as:

```
chore(heart_rate_monitor): Milestone 8 - v1.1.0

- Set the version to 1.1.0+3: 1.1.0 for the new features since 1.0.0,
  and the next unused build number.
- Move the Unreleased changelog entries into 1.1.0's, with its
  requirements and known limitations.
- Update the README's status to 1.1.0.

[AI-Generated 100% Claude Opus]
```

## 6. Check the version reaches the apps

```bash
export PATH="$HOME/development/flutter/bin:$PATH"
flutter build ios --config-only > /dev/null && grep -E 'FLUTTER_BUILD_(NAME|NUMBER)' ios/Flutter/Generated.xcconfig
```

Both must match `X.Y.Z` and `N`. This takes seconds, unlike a build; if it fails, report it. `ios/Flutter/Generated.xcconfig` is ignored by git, so it doesn't dirty the tree.

## 7. Report

- The branch, its base and the commit; the version and build number, and the previous version and tag.
- Any warnings `plan` gave, and what the user decided.
- The changelog entry, in full, so the user can check its wording.
- The docs you changed, and any you asked about.
- Next steps:
  1. Run the pre-merge checks on the branch (`/pre-merge-checks`); they know release and hotfix branches.
  2. Run the manual test plan (`docs/test-plan.md`) on real devices, with release builds.
  3. Fix what they find on the branch, in new commits.
  4. Finish it with the `finish-release-or-hotfix` skill, which merges it into `main`, tags it and merges it back.

Don't push.
