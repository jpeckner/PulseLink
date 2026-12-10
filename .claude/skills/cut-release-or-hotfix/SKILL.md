---
name: cut-release-or-hotfix
description: Cut a PulseLink `release/X.Y.Z` branch from `develop` or a `hotfix/X.Y.Z` branch from `main`. Checks the right base is checked out, clean and up to date, that no other release (or no other hotfix) is open, and that the version is higher than the last one; gives the build number the next unused number; then on the new branch sets the version in pubspec.yaml, moves CHANGELOG.md's Unreleased entries into the new version's entry, brings README.md and the docs up to date, and commits. Use when asked to cut, start or prepare a release or hotfix, or to "bump the version for a release", even if the user doesn't name this skill. Finishing one (merging into main and tagging) is the finish-release-or-hotfix skill.
argument-hint: <release|hotfix> [X.Y.Z]
---

# Cut a release or hotfix

Start a release or hotfix branch with the version bumped and the changelog and docs ready, so what's left is checking it. docs/git-workflow.md's "Releases" and "Hotfixes" sections describe the whole process; this skill is its first half.

`tool/release.py` does everything mechanical: the checks, the branch, the version, the changelog's sections and links, the README's version, the commit and its message. Your part is the changelog entry's wording, the docs only a reader can judge, and the user's decisions. **Never edit `pubspec.yaml`, the changelog's headings or links, or a commit message by hand, and never push.**

## Input

Arguments: `$ARGUMENTS`

- The kind: `release` (new features, from `develop`) or `hotfix` (an urgent fix to the released app, from `main`). If it's missing, ask.
- The version, `MAJOR.MINOR.PATCH`. If it's missing, run `python3 tool/release.py suggest <kind>` and ask the user which, showing what it prints.
- Any other text is a note from the user, and notes override this skill's defaults.

## 1. Cut

```bash
python3 tool/release.py cut <kind> <X.Y.Z>
```

It fetches, checks the cut can start, cuts the branch, sets the version with the next unused build number, moves `[Unreleased]` into a new dated `[X.Y.Z]` section, and sets the version in the README's Status sentence. Then it prints what the entry needs: the history since the last release (if `[Unreleased]` was empty), the requirements from the projects, and the docs that mention the previous version.

- **Exit 1:** it printed `error:` lines and changed nothing. Report each; they're the user's call (which branch to finish first, whether to pull). A hotfix may be cut while a release is open, and a release while a hotfix is open; only two of the same kind are refused.
- **Exit 3:** it printed `warning:` lines (only a patch bump, or a skipped version) and changed nothing. Show them to the user and ask whether to go on; if yes, rerun with `--accept-warnings`. Skip asking if their request already said they wanted that version.

## 2. Write the entry

Edit the new `## [X.Y.Z]` section of `CHANGELOG.md`, below its heading:

- **Open it** with a sentence or two: what the release is (the milestones it covers) and its build number.
- **The entries** say what the user sees, not how it's built, under Keep a Changelog's headings in this order, leaving out empty ones: Added, Changed, Deprecated, Removed, Fixed, Security. If `cut` printed the history, write them from it; for a first release, summarize what the app does, milestone by milestone, from the build plan and the README.
- **A release** ends with `### Requirements` and `### Known limitations`. Copy them from the previous release's section, if there is one, and bring them up to date: drop limitations this release removes, and add new ones. Use the requirement lines `cut` printed, word for word; `commit-cut` checks the versions match the projects.
- **A hotfix** is usually just Fixed, plus a line saying which release it fixes.

## 3. The docs

- **`README.md`:** if `cut` said the Status section has no `Version X.Y.Z` sentence, write one, such as "Version 1.0.0 covers Milestones 1-6; see the [changelog](CHANGELOG.md) for what it does, what it needs and its known limitations." Update the milestone checklist if it's out of date, then read the intro and feature descriptions: anything that describes unreleased or planned work as done must say it's planned.
- **The docs `cut` listed:** update each hit that describes the current release; ask if you can't tell. The changelog's history and the learning log keep old versions, so `cut` leaves them out.
- Don't change code. A release branch holds only what the release needs: the bump, the changelog, the docs, and later the fixes checking it turns up.

## 4. Commit and check

```bash
python3 tool/release.py commit-cut --ai-model "Claude <model>" [<other doc> ...]
python3 tool/release.py verify-config
```

`commit-cut` refuses (exit 1) if anything but `pubspec.yaml`, `CHANGELOG.md`, `README.md` and the docs you name changed, if the entry is empty, or if a release's entry lacks Requirements or Known limitations or its versions differ from the projects. Fix what it says and rerun. If it lists files you didn't mean to change, stop and ask. It commits with the repo's message format and prints the hash.

`verify-config` regenerates the iOS build config in seconds and checks it carries `pubspec.yaml`'s version; report a failure.

## 5. Report

- The branch, its base and the commit; the version and build number, and the previous version and tag.
- Any warnings and what the user decided.
- The changelog entry in full, so the user can check its wording.
- The docs you changed, and any you asked about.
- Next steps:
  1. Run the pre-merge checks on the branch (`/pre-merge-checks`); they know release and hotfix branches.
  2. Run the manual test plan (`docs/test-plan.md`) on real devices, with release builds.
  3. Fix what they find on the branch, in new commits.
  4. Finish it with `/finish-release-or-hotfix`, which merges it into `main`, tags it and merges it back.
